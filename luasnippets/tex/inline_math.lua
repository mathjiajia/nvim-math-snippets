local triggers = require("math-snippets.triggers")
local tex = require("math-snippets.latex")

local gate, matched = triggers.gate, triggers.matched
local word_start = require("luasnip.extras.conditions.expand").word_trig_condition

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

local function surround_with_inline_math(_, snip)
	local captures = snip.captures
	return captures[1] .. "\\(" .. captures[2] .. "\\)" .. captures[3] .. captures[4]
end

local SPACE = triggers.class_bytes("%s")
local LETTER = triggers.class_bytes("[a-zA-Z]")
local DIGIT = triggers.class_bytes("[0-9]")
local MAX_SHORT_TOKEN = 4
local previous_line, previous_start

local function leading_space(line)
	if line == previous_line then
		return previous_start
	end
	previous_line, previous_start = line, nil
	local last = #line
	while last > 0 and SPACE[line:byte(last)] do
		last = last - 1
	end
	local limit = 1
	if not LETTER[line:byte(last)] and not LETTER[line:byte(last - 1)] then
		limit = math.max(1, last - MAX_SHORT_TOKEN)
	end
	local space = last - 1
	while space >= limit and not SPACE[line:byte(space)] do
		space = space - 1
	end
	if space >= limit and (last - space <= MAX_SHORT_TOKEN or DIGIT[line:byte(space + 1)]) then
		previous_start = space
	end
	return previous_start
end

local function whitespace_pattern(trig)
	local anchored = "^" .. trig .. "$"
	return gate(SPACE, function (line_to_cursor)
		local start = leading_space(line_to_cursor)
		if start then
			return matched(line_to_cursor, line_to_cursor:find(anchored, start))
		end
	end)
end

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
		desc = "Insert inline math.",
		hidden = true,
		condition = word_start * tex.in_text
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
