if vim.g.loaded_fast_typing == 1 then
  return
end
vim.g.loaded_fast_typing = 1

local function plugin()
  return require("fast-typing")
end

vim.api.nvim_create_user_command("TypeStart", function(arguments)
  local target_wpm
  if arguments.args ~= "" then
    target_wpm = tonumber(arguments.args)
    if not target_wpm then
      vim.notify(
        "TypeStart accepts an optional numeric target WPM",
        vim.log.levels.ERROR,
        { title = "fast-typing.nvim" }
      )
      return
    end
  end
  plugin().start({ target_wpm = target_wpm })
end, {
  nargs = "?",
  desc = "Start typing practice from the current text buffer",
})

vim.api.nvim_create_user_command("TypeStop", function()
  plugin().stop()
end, { desc = "Stop and freeze the current typing session" })

vim.api.nvim_create_user_command("TypeResume", function()
  plugin().resume()
end, { desc = "Resume a stopped typing session" })

vim.api.nvim_create_user_command("TypeRestart", function()
  plugin().restart()
end, { desc = "Restart the current typing session" })

vim.api.nvim_create_user_command("TypeClose", function()
  plugin().close()
end, { desc = "Close typing practice and restore the source buffer" })

vim.api.nvim_create_user_command("TypeStats", function()
  plugin().stats()
end, { desc = "Reopen or refresh the typing statistics window" })

vim.api.nvim_create_user_command("TypeStatsToggle", function()
  plugin().toggle_stats()
end, { desc = "Hide or show the typing statistics window" })
