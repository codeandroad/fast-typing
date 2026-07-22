local M = {}

local defaults = {
  target_wpm = 60,
  update_interval_ms = 100,
  auto_start_insert = true,
  auto_finish = true,
  float = {
    enabled = true,
    width = 38,
    border = "rounded",
    position = "auto",
    row = 1,
    col = 1,
    title = " Fast Typing ",
  },
  mappings = {
    next_line = "<CR>",
    previous_line = "<S-CR>",
  },
}

M.options = vim.deepcopy(defaults)

local function positive_number(name, value)
  if type(value) ~= "number" or value <= 0 then
    error(("fast-typing: %s must be a positive number"):format(name))
  end
end

function M.setup(options)
  options = options or {}
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(defaults), options)

  positive_number("target_wpm", M.options.target_wpm)
  positive_number("update_interval_ms", M.options.update_interval_ms)
  positive_number("float.width", M.options.float.width)

  local positions = {
    auto = true,
    top_left = true,
    top_right = true,
    bottom_left = true,
    bottom_right = true,
  }
  if not positions[M.options.float.position] then
    error("fast-typing: float.position must be auto, top_left, top_right, bottom_left, or bottom_right")
  end

  return M.options
end

function M.get()
  return M.options
end

return M
