local util = require("fast-typing.util")

local M = {}

local function training_window(session)
  if
    session.source_window
    and vim.api.nvim_win_is_valid(session.source_window)
    and vim.api.nvim_win_get_buf(session.source_window) == session.training_buffer
  then
    return session.source_window
  end

  for _, window in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(window) == session.training_buffer then
      return window
    end
  end
end

local function cursor_screen_position(session)
  local window = training_window(session)
  if not window then
    return
  end

  local cursor = vim.api.nvim_win_get_cursor(window)
  local ok, position = pcall(vim.fn.screenpos, window, cursor[1], cursor[2] + 1)
  if ok and position.row and position.row > 0 and position.col and position.col > 0 then
    return position.row - 1, position.col - 1
  end

  -- screenpos() can return zero in a headless UI. The buffer-relative fallback
  -- preserves predictable auto placement for tests and remote UIs.
  local line_count = math.max(vim.api.nvim_buf_line_count(session.training_buffer), 1)
  local row = ((cursor[1] - 1) / line_count) * math.max(vim.o.lines - 1, 1)
  local col = math.min(cursor[2], math.max(vim.o.columns - 1, 1))
  return row, col
end

local function resolved_position(session)
  local configured = session.config.float.position
  if configured ~= "auto" then
    return configured
  end

  local cursor_row, cursor_col = cursor_screen_position(session)
  if not cursor_row then
    return "top_right"
  end

  local vertical = cursor_row <= vim.o.lines / 2 and "bottom" or "top"
  local horizontal = cursor_col <= vim.o.columns / 2 and "right" or "left"
  return vertical .. "_" .. horizontal
end

local function dimensions(session, line_count)
  local config = session.config.float
  local width = math.max(24, math.min(config.width, vim.o.columns - 4))
  local height = math.max(1, math.min(line_count, vim.o.lines - 4))
  local row = config.row
  local col = config.col
  local position = resolved_position(session)
  session.stats_position = position

  if position:find("bottom", 1, true) then
    row = math.max(0, vim.o.lines - height - config.row - 3)
  end
  if position:find("right", 1, true) then
    col = math.max(0, vim.o.columns - width - config.col - 2)
  end

  return width, height, row, col
end

local function lines_for(session)
  local stats = session.stats
  local state = session.state:upper()
  local target_marker = stats.wpm >= stats.target_wpm and "✓" or "·"

  return {
    ("Status     %s"):format(state),
    ("Time       %s"):format(util.format_duration(stats.elapsed_seconds)),
    ("Progress   %d/%d chars (%3.0f%%)"):format(stats.typed_characters, stats.total_characters, stats.progress),
    ("Material   %d words / %d chars"):format(stats.total_words, stats.total_characters),
    ("Speed      %6.1f WPM"):format(stats.wpm),
    ("Target   %s %6.1f WPM"):format(target_marker, stats.target_wpm),
    ("Errors     %d"):format(stats.wrong_characters),
    ("Accuracy   %6.2f%%"):format(stats.accuracy),
  }
end

local function set_lines(buffer, lines)
  vim.bo[buffer].modifiable = true
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, lines)
  vim.bo[buffer].modifiable = false
end

function M.open(session)
  if not session.config.float.enabled or session.stats_hidden then
    return
  end

  local lines = lines_for(session)
  if not session.stats_buffer or not vim.api.nvim_buf_is_valid(session.stats_buffer) then
    session.stats_buffer = vim.api.nvim_create_buf(false, true)
    vim.bo[session.stats_buffer].bufhidden = "wipe"
    vim.bo[session.stats_buffer].filetype = "fast-typing-stats"
  end
  set_lines(session.stats_buffer, lines)

  local width, height, row, col = dimensions(session, #lines)
  session.stats_window = vim.api.nvim_open_win(session.stats_buffer, false, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = session.config.float.border,
    title = session.config.float.title,
    title_pos = "center",
    focusable = false,
    zindex = 60,
  })
  vim.wo[session.stats_window].winhighlight =
    "Normal:FastTypingStats,FloatBorder:FastTypingStatsBorder,FloatTitle:FastTypingStatsTitle"
  vim.wo[session.stats_window].wrap = false
end

function M.update(session)
  if not session.config.float.enabled or session.stats_hidden then
    return
  end
  if not session.stats_window or not vim.api.nvim_win_is_valid(session.stats_window) then
    M.open(session)
    return
  end

  local lines = lines_for(session)
  set_lines(session.stats_buffer, lines)
  local width, height, row, col = dimensions(session, #lines)
  vim.api.nvim_win_set_config(session.stats_window, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
  })
end

function M.reposition(session)
  if session.stats_hidden or not session.stats_window or not vim.api.nvim_win_is_valid(session.stats_window) then
    return
  end

  local lines = lines_for(session)
  local width, height, row, col = dimensions(session, #lines)
  vim.api.nvim_win_set_config(session.stats_window, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
  })
end

local function close_window(session)
  if session.stats_window and vim.api.nvim_win_is_valid(session.stats_window) then
    vim.api.nvim_win_close(session.stats_window, true)
  end
  session.stats_window = nil
  session.stats_buffer = nil
end

function M.show(session)
  session.stats_hidden = false
  M.update(session)
end

function M.toggle(session)
  if not session.config.float.enabled then
    return false
  end
  if session.stats_window and vim.api.nvim_win_is_valid(session.stats_window) then
    close_window(session)
    session.stats_hidden = true
    return false
  end

  session.stats_hidden = false
  M.open(session)
  return true
end

function M.close(session)
  close_window(session)
  session.stats_hidden = true
end

return M
