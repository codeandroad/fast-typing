local M = {}

local UTF8_CHARACTER = "[%z\1-\127\194-\244][\128-\191]*"

function M.characters(text)
  local result = {}
  local byte = 0
  for character in text:gmatch(UTF8_CHARACTER) do
    local finish = byte + #character
    result[#result + 1] = {
      text = character,
      start_col = byte,
      end_col = finish,
    }
    byte = finish
  end
  return result
end

function M.character_count(text)
  local count = 0
  for _ in text:gmatch(UTF8_CHARACTER) do
    count = count + 1
  end
  return count
end

function M.word_count(lines)
  local count = 0
  for _, line in ipairs(lines) do
    for _ in line:gmatch("%S+") do
      count = count + 1
    end
  end
  return count
end

function M.format_duration(seconds)
  seconds = math.max(seconds or 0, 0)
  local hours = math.floor(seconds / 3600)
  local minutes = math.floor((seconds % 3600) / 60)
  local whole_seconds = math.floor(seconds % 60)
  local tenths = math.floor((seconds - math.floor(seconds)) * 10)

  if hours > 0 then
    return ("%02d:%02d:%02d.%d"):format(hours, minutes, whole_seconds, tenths)
  end
  return ("%02d:%02d.%d"):format(minutes, whole_seconds, tenths)
end

function M.notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "fast-typing.nvim" })
end

return M
