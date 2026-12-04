local api = vim.api
local mkcond = require("luasnip.extras.conditions").make_condition

local function on_top()
	return api.nvim_win_get_cursor(0)[1] <= 3
end

local previous_line, at_line_begin = "", true

local function show_line_begin(line_to_cursor)
	if line_to_cursor ~= previous_line then
		at_line_begin = line_to_cursor:find("^%s*%S*$") ~= nil
		previous_line = line_to_cursor
	end
	return at_line_begin
end

local M = {
	on_top = mkcond(on_top),
	show_line_begin = mkcond(show_line_begin)
}

return M
