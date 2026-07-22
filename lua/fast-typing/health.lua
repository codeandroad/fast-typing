local M = {}

function M.check()
  vim.health.start("fast-typing.nvim")

  if vim.fn.has("nvim-0.10") == 1 then
    vim.health.ok("Neovim 0.10 or newer")
  else
    vim.health.error("Neovim 0.10 or newer is required")
  end

  local ok, plugin = pcall(require, "fast-typing")
  if ok then
    vim.health.ok("Plugin modules load successfully")
    local session = plugin.get_session()
    if session then
      vim.health.info(("Current session state: %s"):format(session.state))
    else
      vim.health.info("No active training session")
    end
  else
    vim.health.error("Plugin modules failed to load: " .. tostring(plugin))
  end
end

return M
