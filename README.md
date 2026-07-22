# fast-typing.nvim

Turn any text or source-code buffer into a focused, non-destructive typing exercise.

The reference document is rendered as gray virtual lines. You type into the editable line immediately below each reference line, while a floating dashboard reports elapsed time, progress, WPM, accuracy, and errors.

## Requirements

- Neovim 0.10 or newer
- No external dependencies

## Installation

With lazy.nvim:

```lua
{
  "codeandroad/fast-typing",
  config = function()
    require("fast-typing").setup({
      target_wpm = 60,
    })
  end,
}
```

For development without a plugin manager:

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/Documents/Dev/nvim-plugins/fast-typing"))
require("fast-typing").setup()
```

## First exercise

1. Open a text-based file containing prose or code.
2. Run `:TypeStart`, or `:TypeStart 80` to use 80 WPM for this session.
3. Type beneath each gray reference line. Press `<CR>` for the next practice line and `<S-CR>` for the previous one.
4. Leave Insert mode and run `:TypeStop` whenever you want to pause and freeze the result.
5. Run `:TypeResume`, `:TypeRestart`, or `:TypeClose` as needed.

The statistics float uses `position = "auto"` by default, so it moves to the
corner diagonally opposite the cursor. Use `:TypeStatsToggle` whenever you want
an entirely unobstructed editing area; timing continues while it is hidden.

Your original buffer is never changed. `:TypeClose` restores it in the window where training started.

## Commands

| Command | Purpose |
| --- | --- |
| `:TypeStart [WPM]` | Start from the current normal text buffer; optionally override target WPM |
| `:TypeStop` | Stop the timer and freeze the current result |
| `:TypeResume` | Resume editing and timing |
| `:TypeRestart` | Clear the attempt and reset the timer |
| `:TypeStats` | Reopen or refresh the statistics float |
| `:TypeStatsToggle` | Hide or show the statistics float without stopping the timer |
| `:TypeClose` | End the session and restore the source buffer |

## Configuration

```lua
require("fast-typing").setup({
  target_wpm = 60,
  update_interval_ms = 100,
  auto_start_insert = true,
  auto_finish = true,
  float = {
    enabled = true,
    width = 38,
    border = "rounded",
    position = "auto", -- auto, top_left, top_right, bottom_left, bottom_right
    row = 1,
    col = 1,
    title = " Fast Typing ",
  },
  mappings = {
    next_line = "<CR>",
    previous_line = "<S-CR>",
  },
})
```

Set a mapping to an empty string to disable it. All mappings are buffer-local and exist only in the practice buffer.

## Included practice materials

The [`samples`](samples) directory contains original prose, punctuation, Lua,
and Rust exercises. Open any sample and run `:TypeStart`:

```sh
nvim samples/prose-beginner.txt
```

See [`samples/README.md`](samples/README.md) for focus areas and suggested WPM
targets.

## Statistics

- **WPM** uses the conventional `(typed characters / 5) / elapsed minutes` formula.
- **Errors** counts typed characters that differ from the reference at the same position, plus extra characters. Untyped characters are not errors.
- **Accuracy** is correct typed characters divided by all typed characters.
- **Characters** excludes newline separators. Unicode characters count as one character.
- **Completion** requires every practice line to exactly match its reference line.

## Highlight customization

The defaults link into your colorscheme. Override them after your colorscheme loads:

```lua
vim.api.nvim_set_hl(0, "FastTypingReference", { fg = "#6c7086", italic = true })
vim.api.nvim_set_hl(0, "FastTypingCorrect", { fg = "#a6e3a1" })
vim.api.nvim_set_hl(0, "FastTypingWrong", { fg = "#f38ba8", underline = true })
```

See `:help fast-typing` for the complete in-editor guide.

Run `:checkhealth fast-typing` to verify the Neovim version and plugin modules.

## Development

```sh
make test
```

The test suite runs in a clean headless Neovim instance and verifies source preservation, lifecycle commands, statistics, Unicode handling, and restoration.
