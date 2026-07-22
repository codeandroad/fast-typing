local failures = {}

local function check(condition, message)
  if not condition then
    failures[#failures + 1] = message
  end
end

local function approximately(actual, expected, tolerance, message)
  check(math.abs(actual - expected) <= tolerance, message .. (" (got %.4f)"):format(actual))
end

local typing = require("fast-typing")
typing.setup({
  target_wpm = 50,
  auto_start_insert = false,
  auto_finish = false,
  float = { enabled = true },
})

check(vim.fn.exists(":TypeStart") == 2, "TypeStart command was not registered")
check(vim.fn.exists(":TypeStop") == 2, "TypeStop command was not registered")
check(vim.fn.exists(":TypeStatsToggle") == 2, "TypeStatsToggle command was not registered")

local source = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(source)
vim.api.nvim_buf_set_lines(source, 0, -1, false, { "hello world", "rust!" })
vim.bo[source].modified = false

local session = typing.start()
check(session ~= nil, "session did not start")
check(vim.api.nvim_get_current_buf() ~= source, "source buffer was not replaced by a training buffer")
check(vim.api.nvim_buf_get_lines(source, 0, -1, false)[1] == "hello world", "source buffer was modified")
check(vim.api.nvim_win_is_valid(session.stats_window), "statistics float was not opened")
check(session.stats_position:find("bottom", 1, true) ~= nil, "statistics float did not start away from the cursor")

typing.toggle_stats()
check(session.stats_hidden, "statistics float was not marked hidden")
check(not session.stats_window, "statistics float window was retained after hiding")
require("fast-typing.session").refresh(false)
check(not session.stats_window, "periodic refresh reopened a hidden statistics float")
typing.toggle_stats()
check(vim.api.nvim_win_is_valid(session.stats_window), "statistics float did not reopen")

vim.api.nvim_buf_set_lines(session.training_buffer, 0, -1, false, { "hello", "rust", "extra" })
require("fast-typing.session").refresh(true)
check(#vim.api.nvim_buf_get_lines(session.training_buffer, 0, -1, false) == 2, "extra pasted lines were not trimmed")

vim.api.nvim_buf_set_lines(session.training_buffer, 0, -1, false, { "hello worlx", "rust!" })
require("fast-typing.session").refresh(true)
local result = typing.stats()
check(result.total_words == 3, "word count should be 3")
check(result.total_characters == 16, "character count should be 16")
check(result.typed_characters == 16, "typed character count should be 16")
check(result.wrong_characters == 1, "wrong character count should be 1")
check(result.correct_characters == 15, "correct character count should be 15")
approximately(result.accuracy, 93.75, 0.001, "accuracy should be 93.75%")

typing.stop()
check(typing.get_session().state == "stopped", "session did not stop")
check(not vim.bo[session.training_buffer].modifiable, "stopped training buffer should be frozen")

typing.resume()
check(typing.get_session().state == "running", "session did not resume")
check(vim.bo[session.training_buffer].modifiable, "resumed training buffer should be editable")

typing.restart()
local restarted = vim.api.nvim_buf_get_lines(session.training_buffer, 0, -1, false)
check(restarted[1] == "" and restarted[2] == "", "restart did not clear typed text")

local unicode_stats = require("fast-typing.stats").calculate({ "你好 rust" }, { "你坏 rust" }, 60, 60)
check(unicode_stats.total_characters == 7, "Unicode characters were not counted correctly")
check(unicode_stats.wrong_characters == 1, "Unicode mismatch was not counted correctly")

typing.close()
check(vim.api.nvim_get_current_buf() == source, "source buffer was not restored")
check(typing.get_session() == nil, "closed session was retained")

typing.setup({
  auto_start_insert = false,
  auto_finish = false,
  float = { enabled = true, position = "auto" },
})
local long_source = vim.api.nvim_create_buf(true, false)
local long_material = {}
for index = 1, 40 do
  long_material[index] = ("practice line %02d"):format(index)
end
vim.api.nvim_set_current_buf(long_source)
vim.api.nvim_buf_set_lines(long_source, 0, -1, false, long_material)
vim.bo[long_source].modified = false
local long_session = typing.start()
local initial_position = long_session.stats_position
vim.api.nvim_win_set_cursor(0, { #long_material, 0 })
vim.cmd("normal! zb")
require("fast-typing.ui").reposition(long_session)
check(initial_position:find("bottom", 1, true) ~= nil, "auto position should begin at the bottom")
check(long_session.stats_position:find("top", 1, true) ~= nil, "auto position did not move above a low cursor")
typing.close()

typing.setup({
  auto_start_insert = false,
  auto_finish = true,
  float = { enabled = false },
})
local completion_source = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(completion_source)
vim.api.nvim_buf_set_lines(completion_source, 0, -1, false, { "done" })
vim.bo[completion_source].modified = false
local completion_session = typing.start()
vim.api.nvim_buf_set_lines(completion_session.training_buffer, 0, -1, false, { "done" })
require("fast-typing.session").refresh(true)
vim.wait(250, function()
  return typing.get_session().state == "completed"
end, 10)
check(typing.get_session().state == "completed", "exact input did not auto-complete the session")
typing.close()

if #failures > 0 then
  for _, failure in ipairs(failures) do
    io.stderr:write("FAIL: " .. failure .. "\n")
  end
  vim.cmd.cquit()
else
  print("fast-typing.nvim: all tests passed")
  vim.cmd.quitall({ bang = true })
end
