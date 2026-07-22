local config = require("fast-typing.config")
local session = require("fast-typing.session")

local M = {}

function M.setup(options)
  return config.setup(options)
end

function M.start(options)
  return session.start(options)
end

function M.stop()
  return session.stop(false)
end

function M.resume()
  return session.resume()
end

function M.restart()
  return session.restart()
end

function M.close(options)
  return session.close(options)
end

function M.stats()
  return session.show_stats()
end

function M.toggle_stats()
  return session.toggle_stats()
end

function M.get_session()
  return session.get_current()
end

return M
