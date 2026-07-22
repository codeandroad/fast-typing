.PHONY: test

test:
	nvim --headless -u tests/minimal_init.lua -i NONE -c "luafile tests/run.lua"
