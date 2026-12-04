local api = vim.api
local mkcond = require("luasnip.extras.conditions").make_condition

local function on_top()
	return api.nvim_win_get_cursor(0)[1] <= 3
end

local function show_line_begin(line_to_cursor)
	return line_to_cursor:find("^%s*%S*$") ~= nil
end

local M = {
	on_top = mkcond(on_top),
	show_line_begin = mkcond(show_line_begin)
}

return M
