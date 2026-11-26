local tex = require("math-snippets.latex")

local text_opts = { condition = tex.in_text }
local spacing_group = vim.api.nvim_create_augroup("math-snippets.inline-space", { clear = true })

local function appended_space_after_insert()
	vim.api.nvim_clear_autocmds({ group = spacing_group, event = "InsertCharPre", buf = 0 })
	vim.api.nvim_create_autocmd("InsertCharPre", {
		group = spacing_group,
		callback = function ()
			local col = vim.api.nvim_win_get_cursor(0)[2]
			if col >= 2 and vim.api.nvim_get_current_line():sub(col - 1, col) == [[\)]] and vim.v.char:find("%a") then
				vim.v.char = " " .. vim.v.char
			end
		end,
		buf = 0,
		once = true,
		desc = "Auto Add a Space after Inline Math"
	})
end

---@param _    string[]
---@param snip table
---@return string
local function surround_with_inline_math(_, snip)
	local captures = snip.captures
	return captures[1] .. "\\(" .. captures[2] .. "\\)" .. captures[3] .. captures[4]
end

---@type table<integer, boolean>
local SPACE = {}
for byte = 0, 255 do
	SPACE[byte] = string.char(byte):find("^%s") ~= nil
end

---@param tail string
---@param from integer?
---@param _    integer?
---@param ...  string
---@return string?, string[]?
local function matched(tail, from, _, ...)
	if from then
		return tail, { ... }
	end
end

local previous_line, previous_tail

---@param line_to_cursor string
---@return string?
local function whitespace_tail(line_to_cursor)
	if line_to_cursor == previous_line then
		return previous_tail
	end
	previous_line, previous_tail = line_to_cursor, nil
	local last = #line_to_cursor
	local token_end = last
	while token_end > 0 and SPACE[line_to_cursor:byte(token_end)] do
		token_end = token_end - 1
	end
	if token_end == last then
		return nil
	end
	local space = token_end
	while space > 0 and not SPACE[line_to_cursor:byte(space)] do
		space = space - 1
	end
	if space > 0 then
		previous_tail = line_to_cursor:sub(space)
	end
	return previous_tail
end

---@param trig string
---@return fun(line_to_cursor: string): string?, string[]?
local function whitespace_pattern(trig)
	local anchored = "^" .. trig .. "$"
	return function (line_to_cursor)
		local tail = whitespace_tail(line_to_cursor)
		if tail then
			return matched(tail, tail:find(anchored))
		end
	end
end

---@param token string
---@param name  string
local function automatic_inline_math(token, name)
	return s({
		trig = "(%s)" .. token .. "(%s+)",
		name = name,
		wordTrig = false,
		trigEngine = whitespace_pattern,
		hidden = true
	}, f(surround_with_inline_math), text_opts)
end

local autosnips = {
	automatic_inline_math("([b-zB-HJ-Z0-9])([,;.%-%)]?)", "single-letter variable"),

	automatic_inline_math("([0-9]+[a-zA-Z]+)([,;.%)]?)", "surround word starting with number"),

	automatic_inline_math("(%w[-_+=><]%w)([,;.%)]?)", "surround i+1"),

	s({
		trig = "mk",
		name = "inline math",
		desc = "Insert inline Math Environment.",
		hidden = true,
		condition = tex.in_text
	},
		fmt([[\({}\){}]], { i(1), i(0) }), {
			callbacks = {
				[-1] = {
					[events.leave] = appended_space_after_insert
				}
			}
		})
}

return nil, autosnips
