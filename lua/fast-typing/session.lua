local config = require("fast-typing.config")
local stats = require("fast-typing.stats")
local ui = require("fast-typing.ui")
local util = require("fast-typing.util")

local M = {}

local reference_namespace = vim.api.nvim_create_namespace("fast-typing-reference")
local feedback_namespace = vim.api.nvim_create_namespace("fast-typing-feedback")
local current

local function elapsed(session)
  local result = session.elapsed_seconds
  if session.state == "running" then
    result = result + (vim.uv.hrtime() - session.started_at) / 1e9
  end
  return result
end

local function typed_lines(session)
  if not vim.api.nvim_buf_is_valid(session.training_buffer) then
    return {}
  end
  return vim.api.nvim_buf_get_lines(session.training_buffer, 0, -1, false)
end

local function render_reference(session)
  vim.api.nvim_buf_clear_namespace(session.training_buffer, reference_namespace, 0, -1)
  for index, line in ipairs(session.reference) do
    vim.api.nvim_buf_set_extmark(session.training_buffer, reference_namespace, index - 1, 0, {
      virt_lines = { { { line == "" and " " or line, "FastTypingReference" } } },
      virt_lines_above = true,
      priority = 50,
    })
  end
end

local function highlight_line(buffer, row, expected, actual_line)
  local actual = util.characters(actual_line)
  local range_start
  local range_end
  local range_highlight

  local function flush()
    if range_start then
      vim.api.nvim_buf_set_extmark(buffer, feedback_namespace, row, range_start, {
        end_col = range_end,
        hl_group = range_highlight,
        priority = 120,
      })
    end
    range_start, range_end, range_highlight = nil, nil, nil
  end

  for index, character in ipairs(actual) do
    local highlight = expected[index] and expected[index].text == character.text and "FastTypingCorrect"
      or "FastTypingWrong"
    if highlight ~= range_highlight then
      flush()
      range_start = character.start_col
      range_highlight = highlight
    end
    range_end = character.end_col
  end
  flush()
end

local function render_feedback(session, lines)
  vim.api.nvim_buf_clear_namespace(session.training_buffer, feedback_namespace, 0, -1)
  for index, actual_line in ipairs(lines) do
    highlight_line(session.training_buffer, index - 1, session.reference_metadata.characters[index] or {}, actual_line)
  end
end

local function stop_timer(session)
  if session.timer and not session.timer:is_closing() then
    session.timer:stop()
  end
end

local function start_timer(session)
  if not session.timer or session.timer:is_closing() then
    session.timer = vim.uv.new_timer()
    session.timer:unref()
  end
  session.timer:start(
    0,
    session.config.update_interval_ms,
    vim.schedule_wrap(function()
      if current == session and session.state == "running" then
        M.refresh(false)
      end
    end)
  )
end

local function normalize_lines(session)
  local lines = typed_lines(session)
  local expected_count = #session.reference
  if #lines == expected_count then
    return lines
  end

  while #lines < expected_count do
    lines[#lines + 1] = ""
  end
  while #lines > expected_count do
    table.remove(lines)
  end

  session.internal_change = true
  vim.api.nvim_buf_set_lines(session.training_buffer, 0, -1, false, lines)
  session.internal_change = false
  render_reference(session)
  return lines
end

local function set_training_modifiable(session, value)
  if vim.api.nvim_buf_is_valid(session.training_buffer) then
    vim.bo[session.training_buffer].modifiable = value
    vim.bo[session.training_buffer].modified = false
  end
end

local function final_message(session)
  local error_label = session.stats.wrong_characters == 1 and "error" or "errors"
  return ("%s — %.1f WPM, %.2f%% accuracy, %d %s, %s"):format(
    session.state == "completed" and "Training completed" or "Training stopped",
    session.stats.wpm,
    session.stats.accuracy,
    session.stats.wrong_characters,
    error_label,
    util.format_duration(session.stats.elapsed_seconds)
  )
end

function M.refresh(text_changed)
  local session = current
  if not session or session.state == "closed" or not vim.api.nvim_buf_is_valid(session.training_buffer) then
    return
  end

  local lines = text_changed and normalize_lines(session) or typed_lines(session)
  session.stats =
    stats.calculate(session.reference, lines, elapsed(session), session.target_wpm, session.reference_metadata)

  if text_changed then
    render_feedback(session, lines)
    vim.bo[session.training_buffer].modified = false
  end
  ui.update(session)

  if
    text_changed
    and session.state == "running"
    and session.config.auto_finish
    and session.stats.complete
    and not session.finishing
  then
    session.finishing = true
    vim.schedule(function()
      if current == session and session.state == "running" then
        if vim.api.nvim_get_current_buf() == session.training_buffer then
          vim.cmd.stopinsert()
        end
        M.stop(true)
      end
      session.finishing = false
    end)
  end
end

local function move_line(session, delta)
  if vim.api.nvim_get_current_buf() ~= session.training_buffer then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row = math.max(1, math.min(#session.reference, cursor[1] + delta))
  local line = vim.api.nvim_buf_get_lines(session.training_buffer, row - 1, row, false)[1] or ""
  vim.api.nvim_win_set_cursor(0, { row, #line })
end

local function set_mappings(session)
  local mappings = session.config.mappings
  if mappings.next_line and mappings.next_line ~= "" then
    vim.keymap.set("i", mappings.next_line, function()
      move_line(session, 1)
    end, { buffer = session.training_buffer, silent = true, desc = "Fast Typing: next line" })
  end
  if mappings.previous_line and mappings.previous_line ~= "" then
    vim.keymap.set("i", mappings.previous_line, function()
      move_line(session, -1)
    end, { buffer = session.training_buffer, silent = true, desc = "Fast Typing: previous line" })
  end
end

local function set_autocommands(session)
  session.augroup = vim.api.nvim_create_augroup("FastTypingSession" .. session.training_buffer, { clear = true })
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = session.augroup,
    buffer = session.training_buffer,
    callback = function()
      if not session.internal_change then
        M.refresh(true)
      end
    end,
  })
  vim.api.nvim_create_autocmd("VimResized", {
    group = session.augroup,
    callback = function()
      if current == session then
        ui.update(session)
      end
    end,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
    group = session.augroup,
    buffer = session.training_buffer,
    callback = function()
      if current == session then
        ui.reposition(session)
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinScrolled", {
    group = session.augroup,
    callback = function()
      if current == session then
        ui.reposition(session)
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = session.augroup,
    buffer = session.training_buffer,
    callback = function()
      if current == session then
        M.close({ restore = false, delete_buffer = false, silent = true })
      end
    end,
  })
end

function M.start(options)
  options = options or {}
  if current and current.state ~= "closed" then
    util.notify("A training session is already active; use :TypeClose first", vim.log.levels.WARN)
    return nil
  end

  local source_buffer = vim.api.nvim_get_current_buf()
  if vim.bo[source_buffer].buftype ~= "" then
    util.notify("TypeStart requires a normal text buffer", vim.log.levels.ERROR)
    return nil
  end

  local reference = vim.api.nvim_buf_get_lines(source_buffer, 0, -1, false)
  local contains_nul = false
  for _, line in ipairs(reference) do
    if line:find("\0", 1, true) then
      contains_nul = true
      break
    end
  end
  if contains_nul then
    util.notify("The current buffer appears to contain binary data", vim.log.levels.ERROR)
    return nil
  end

  local reference_metadata = stats.prepare(reference)
  if reference_metadata.total_characters == 0 then
    util.notify("The current buffer has no trainable characters", vim.log.levels.ERROR)
    return nil
  end

  local plugin_config = vim.deepcopy(config.get())
  local target_wpm = options.target_wpm or plugin_config.target_wpm
  if type(target_wpm) ~= "number" or target_wpm <= 0 then
    util.notify("Target WPM must be a positive number", vim.log.levels.ERROR)
    return nil
  end

  local training_buffer = vim.api.nvim_create_buf(false, true)
  local source_name = vim.api.nvim_buf_get_name(source_buffer)
  local display_name = source_name == "" and "untitled" or vim.fn.fnamemodify(source_name, ":t")
  pcall(vim.api.nvim_buf_set_name, training_buffer, ("fast-typing://%d/%s"):format(source_buffer, display_name))
  vim.api.nvim_buf_set_lines(training_buffer, 0, -1, false, vim.fn["repeat"]({ "" }, #reference))
  vim.bo[training_buffer].buftype = "nofile"
  vim.bo[training_buffer].bufhidden = "hide"
  vim.bo[training_buffer].swapfile = false
  vim.bo[training_buffer].undofile = false
  vim.bo[training_buffer].filetype = "fast-typing"

  current = {
    state = "running",
    source_buffer = source_buffer,
    source_window = vim.api.nvim_get_current_win(),
    training_buffer = training_buffer,
    reference = reference,
    reference_metadata = reference_metadata,
    target_wpm = target_wpm,
    config = plugin_config,
    elapsed_seconds = 0,
    started_at = vim.uv.hrtime(),
  }
  vim.b[training_buffer].fast_typing_session = true
  vim.api.nvim_win_set_buf(current.source_window, training_buffer)

  vim.api.nvim_set_hl(0, "FastTypingReference", { default = true, link = "Comment" })
  vim.api.nvim_set_hl(0, "FastTypingCorrect", { default = true, link = "DiagnosticOk" })
  vim.api.nvim_set_hl(0, "FastTypingWrong", { default = true, link = "DiagnosticError" })
  vim.api.nvim_set_hl(0, "FastTypingStats", { default = true, link = "NormalFloat" })
  vim.api.nvim_set_hl(0, "FastTypingStatsBorder", { default = true, link = "FloatBorder" })
  vim.api.nvim_set_hl(0, "FastTypingStatsTitle", { default = true, link = "FloatTitle" })

  render_reference(current)
  set_mappings(current)
  set_autocommands(current)
  M.refresh(true)
  start_timer(current)

  if plugin_config.auto_start_insert then
    vim.cmd.startinsert()
  end
  return current
end

function M.stop(completed)
  local session = current
  if not session or session.state == "closed" then
    util.notify("No training session is active", vim.log.levels.WARN)
    return nil
  end
  if session.state ~= "running" then
    util.notify("The training session is already stopped", vim.log.levels.WARN)
    return session.stats
  end

  session.elapsed_seconds = elapsed(session)
  session.state = completed and "completed" or "stopped"
  stop_timer(session)
  set_training_modifiable(session, false)
  M.refresh(false)
  util.notify(final_message(session))
  return session.stats
end

function M.resume()
  local session = current
  if not session or session.state == "closed" then
    util.notify("No stopped training session is available", vim.log.levels.WARN)
    return nil
  end
  if session.state == "running" then
    util.notify("The training session is already running", vim.log.levels.WARN)
    return session
  end

  session.state = "running"
  session.started_at = vim.uv.hrtime()
  set_training_modifiable(session, true)
  start_timer(session)
  M.refresh(false)
  if session.config.auto_start_insert and vim.api.nvim_get_current_buf() == session.training_buffer then
    vim.cmd.startinsert()
  end
  return session
end

function M.restart()
  local session = current
  if not session or session.state == "closed" then
    util.notify("No training session is available", vim.log.levels.WARN)
    return nil
  end

  stop_timer(session)
  set_training_modifiable(session, true)
  session.internal_change = true
  vim.api.nvim_buf_set_lines(session.training_buffer, 0, -1, false, vim.fn["repeat"]({ "" }, #session.reference))
  session.internal_change = false
  session.elapsed_seconds = 0
  session.started_at = vim.uv.hrtime()
  session.state = "running"
  render_reference(session)
  M.refresh(true)
  start_timer(session)
  if vim.api.nvim_get_current_buf() == session.training_buffer then
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    if session.config.auto_start_insert then
      vim.cmd.startinsert()
    end
  end
  return session
end

function M.show_stats()
  if not current or current.state == "closed" then
    util.notify("No training session is available", vim.log.levels.WARN)
    return nil
  end
  M.refresh(false)
  ui.show(current)
  return current.stats
end

function M.toggle_stats()
  if not current or current.state == "closed" then
    util.notify("No training session is available", vim.log.levels.WARN)
    return nil
  end
  return ui.toggle(current)
end

function M.close(options)
  options = options or {}
  local session = current
  if not session then
    if not options.silent then
      util.notify("No training session is available", vim.log.levels.WARN)
    end
    return
  end

  if session.state == "running" then
    session.elapsed_seconds = elapsed(session)
  end
  stop_timer(session)
  if session.timer and not session.timer:is_closing() then
    session.timer:close()
  end
  ui.close(session)

  if session.augroup then
    pcall(vim.api.nvim_del_augroup_by_id, session.augroup)
  end
  local restore = options.restore ~= false
  if restore and vim.api.nvim_buf_is_valid(session.source_buffer) then
    local target_window = vim.api.nvim_win_is_valid(session.source_window) and session.source_window
      or vim.api.nvim_get_current_win()
    if vim.api.nvim_win_is_valid(target_window) then
      vim.api.nvim_win_set_buf(target_window, session.source_buffer)
    end
  end

  session.state = "closed"
  if options.delete_buffer ~= false and vim.api.nvim_buf_is_valid(session.training_buffer) then
    pcall(vim.api.nvim_buf_delete, session.training_buffer, { force = true })
  end
  current = nil
end

function M.get_current()
  return current
end

return M
