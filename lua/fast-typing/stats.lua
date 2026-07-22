local util = require("fast-typing.util")

local M = {}

function M.prepare(reference)
  local total_characters = 0
  local characters = {}

  for index, line in ipairs(reference) do
    characters[index] = util.characters(line)
    total_characters = total_characters + #characters[index]
  end

  return {
    characters = characters,
    total_characters = total_characters,
    total_words = util.word_count(reference),
  }
end

function M.calculate(reference, typed, elapsed_seconds, target_wpm, prepared)
  prepared = prepared or M.prepare(reference)
  local typed_characters = 0
  local correct_characters = 0
  local wrong_characters = 0
  local complete = true

  for index, expected_line in ipairs(reference) do
    local actual_line = typed[index] or ""
    local expected = prepared.characters[index]
    local actual = util.characters(actual_line)

    typed_characters = typed_characters + #actual
    if actual_line ~= expected_line then
      complete = false
    end

    for character_index, character in ipairs(actual) do
      if expected[character_index] and expected[character_index].text == character.text then
        correct_characters = correct_characters + 1
      else
        wrong_characters = wrong_characters + 1
      end
    end
  end

  for index = #reference + 1, #typed do
    local extra = util.character_count(typed[index])
    typed_characters = typed_characters + extra
    wrong_characters = wrong_characters + extra
    if extra > 0 then
      complete = false
    end
  end

  local elapsed = math.max(elapsed_seconds or 0, 0)
  local accuracy = typed_characters == 0 and 100 or (correct_characters / typed_characters) * 100
  local wpm = elapsed == 0 and 0 or (typed_characters / 5) / (elapsed / 60)
  local progress = prepared.total_characters == 0 and 100
    or math.min((typed_characters / prepared.total_characters) * 100, 100)

  return {
    total_words = prepared.total_words,
    total_characters = prepared.total_characters,
    typed_characters = typed_characters,
    correct_characters = correct_characters,
    wrong_characters = wrong_characters,
    accuracy = accuracy,
    wpm = wpm,
    target_wpm = target_wpm,
    progress = progress,
    elapsed_seconds = elapsed,
    complete = complete,
  }
end

return M
