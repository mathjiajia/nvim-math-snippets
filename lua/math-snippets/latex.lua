local api = vim.api
local ts = vim.treesitter
local mkcond = require("luasnip.extras.conditions").make_condition

local function node_text(node, bufnr)
	local start_row, start_col, end_row, end_col = node:range()
	if end_col == 0 then
		return ts.get_node_text(node, bufnr)
	end
	local lines = api.nvim_buf_get_text(bufnr, start_row, start_col, end_row, end_col)
	return lines[2] and table.concat(lines, "\n") or lines[1] or ""
end

local function matcher(...)
	local patterns = { ... }
	local count = #patterns
	return function (value)
		if type(value) ~= "string" then
			return false
		end
		for index = 1, count do
			if value:find(patterns[index]) then
				return true
			end
		end
		return false
	end
end

local MATH_NODES = matcher("equation", "formula")
local ALIGN_ENVS = matcher("align", "array", "matrix", "case", "^split$")
local MATH_ENVS = matcher("math", "equation", "multline", "gather", "tikzcd")
local MODE_PRESERVING_ENVS = { subequations = true }
local BULLET_ENVS = matcher("itemize", "enumerate", "description")
local COLUMN_ARGUMENT_ENVS = { array = true, alignat = true, alignedat = true }
local TEXT_COMMANDS = matcher("text", "emph", "box$", "operatorname", "tag")
local UNIT_COMMANDS = { SI = true, si = true, qty = true, unit = true, num = true }
local MODE_PRESERVING_COMMANDS = { textcolor = true, textwidth = true }
local OPAQUE_COMMANDS = matcher("^z.*label", "^z.*ref")
local OPAQUE_NODES = matcher("comment", "code", "label", "verbatim", "listing", "minted", "asy", "sage", "uri", "path")

local node_roles = setmetatable({
	begin = "argument",
	["end"] = "argument",
	citation = "argument",
	generic_environment = "environment",
	math_environment = "environment",
	generic_command = "command",
	text_mode = "text",
	["$$"] = "delimiter"
}, {
	__index = function (roles, kind)
		local role = OPAQUE_NODES(kind) and "opaque" or MATH_NODES(kind) and "math" or false
		roles[kind] = role
		return role
	end
})

local function field(node, name)
	return node:field(name)[1]
end

local function child_or_field(node, index, kind, name)
	local child = node:child(index)
	if child and child:type() == kind then
		return child
	end
	return field(node, name)
end

local function environment_name(node, bufnr)
	local begin = child_or_field(node, 0, "begin", "begin")
	local name = begin and child_or_field(begin, 1, "curly_group_text", "name")
	if name then
		local text = node_text(name, bufnr):match("^%{%s*([^}%s]+)%s*%}$")
		return text and (text:gsub("%*$", ""))
	end
end

local function command_name(node, bufnr)
	local command = child_or_field(node, 0, "command_name", "command")
	if command then
		return node_text(command, bufnr):match("^\\?(.-)%*?$")
	end
end

local function unclosed(node)
	if not node:has_error() then
		return false
	end
	local last = node:child(node:child_count() - 1)
	while last do
		if last:missing() then
			return true
		end
		last = last:child(last:child_count() - 1)
	end
	return false
end

local function in_scope(node, row, col, kind)
	local start_row, start_col, end_row, end_col = node:range()
	if row < start_row or (row == start_row and col <= start_col) then
		return false
	end
	if row < end_row or (row == end_row and col < end_col) then
		return true
	end
	if row ~= end_row or col ~= end_col then
		return false
	end
	kind = kind or node:type()
	return kind == "line_comment" or kind == "comment" or kind == "source_code" or unclosed(node)
end

local function is_math(mode)
	return mode == "math" or mode == "align" or mode == "tikzcd"
end

local function command_mode(command)
	if command == "ensuremath" then
		return "math"
	end
	if not MODE_PRESERVING_COMMANDS[command] and (UNIT_COMMANDS[command] or TEXT_COMMANDS(command)) then
		return "text"
	end
end

local function environment_mode(env, kind)
	if env and not MODE_PRESERVING_ENVS[env] then
		if ALIGN_ENVS(env) then
			return "align"
		end
		if env == "tikzcd" then
			return "tikzcd"
		end
		if MATH_ENVS(env) then
			return "math"
		end
	end
	if kind == "math_environment" then
		return "math"
	end
end

local function ancestor_path(root, point)
	local node = root:descendant_for_range(unpack(point))
	local path = {}
	while node and root and root ~= node do
		path[#path + 1] = root
		root = root:child_with_descendant(node)
	end
	path[#path + 1] = node
	return path
end

local function classify(tree, point, bufnr, row, col)
	if not tree then
		return "text"
	end
	local mode
	local bullets = false
	local path = ancestor_path(tree:root(), point)
	for depth = #path, 1, -1 do
		local node, child = path[depth], path[depth + 1]
		local kind = node:type()
		local role = node_roles[kind]
		if role and in_scope(node, row, col, kind) then
			if role == "opaque" then
				return "text"
			elseif role == "argument" then
				local math_in_note = is_math(mode) and child
					and (child == field(node, "options") or child == field(node, "prenote") or child == field(node, "postnote"))
				if not math_in_note then
					return "text"
				end
			elseif role == "command" then
				local command = command_name(node, bufnr)
				if OPAQUE_COMMANDS(command) then
					return "text"
				end
				mode = mode or command_mode(command)
			elseif role == "environment" then
				local column = child and child:type() == "curly_group" and child == node:named_child(1)
				if column or not is_math(mode) then
					local env = environment_name(node, bufnr)
					if column and COLUMN_ARGUMENT_ENVS[env] and in_scope(child, row, col) then
						return "text"
					end
					mode = mode or environment_mode(env, kind)
					bullets = bullets or BULLET_ENVS(env)
				end
			elseif role == "delimiter" then
				local start_row, start_col = node:start()
				if start_row == row and start_col + 1 == col then
					mode = mode or "math"
				end
			else
				mode = mode or role
			end
		end
	end
	if is_math(mode) then
		return mode
	end
	return bullets and "bullets" or "text"
end

local function context_ranges(bufnr, cursor_range)
	if not ts.highlighter.active[bufnr] then
		return cursor_range
	end
	local ranges = { { cursor_range[1], cursor_range[2] } }
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		if api.nvim_win_get_buf(win) == bufnr then
			ranges[#ranges + 1] = { vim.fn.line("w0", win) - 1, vim.fn.line("w$", win) + 1 }
		end
	end
	table.sort(ranges, function (a, b) return a[1] < b[1] end)
	local count = 1
	for index = 2, #ranges do
		local previous, current = ranges[count], ranges[index]
		if current[1] <= previous[2] then
			previous[2] = math.max(previous[2], current[2])
		else
			count = count + 1
			ranges[count] = current
		end
	end
	for index = #ranges, count + 1, -1 do
		ranges[index] = nil
	end
	return count == 1 and ranges[1] or ranges
end

local function language_at(language_tree, point)
	for lang, child in pairs(language_tree:children()) do
		if lang ~= "comment" and child:contains(point) then
			return language_at(child, point)
		end
	end
	return language_tree
end

local function parse_context(parser, bufnr, row, col, range)
	if not parser:is_valid(false, range) then
		parser:parse(context_ranges(bufnr, range))
	end
	local lookup_col = math.max(col - 1, 0)
	local point = { row, lookup_col, row, lookup_col }
	local language_tree = language_at(parser, point)
	while language_tree:lang() ~= "latex" do
		if col ~= 0 then
			return "text"
		end
		local parent = language_tree:parent()
		if not parent then
			return "text"
		end
		local tree = language_tree:tree_for_range(point)
		if not tree then
			return "text"
		end
		local start_row, start_col = tree:root():start()
		if start_row ~= row or start_col ~= col then
			return "text"
		end
		language_tree = parent
	end
	return classify(language_tree:tree_for_range(point), point, bufnr, row, col)
end

local cache = {}

local function get_context()
	local bufnr = api.nvim_get_current_buf()
	local cursor = api.nvim_win_get_cursor(0)
	local row, col = cursor[1] - 1, cursor[2]
	local tick = api.nvim_buf_get_changedtick(bufnr)
	local lang = ts.language.get_lang(api.nvim_get_option_value("filetype", { buf = bufnr }))
	local parser = lang and ts.get_parser(bufnr, lang)
	if not parser then
		return "text"
	end
	local range = cache.row == row and cache.range or { row, row + 1 }
	if cache.bufnr == bufnr and cache.tick == tick and cache.row == row and cache.col == col and cache.parser == parser
		and parser:is_valid(false, range) then
		return cache.context
	end

	local parsed, context = pcall(parse_context, parser, bufnr, row, col, range)
	if not parsed then
		vim.notify_once("nvim-math-snippets: context detection failed: " .. tostring(context), vim.log.levels.WARN)
		return "text"
	end
	cache.bufnr, cache.tick, cache.row, cache.col = bufnr, tick, row, col
	cache.parser, cache.range, cache.context = parser, range, context
	return context
end

local class_query
---@type table<integer, { tick: integer, parser: table, result: boolean, no_class: boolean }>
local beamer_cache = {}

api.nvim_create_autocmd("BufUnload", {
	group = api.nvim_create_augroup("math_snippets_beamer_cache", { clear = true }),
	callback = function (event)
		beamer_cache[event.buf] = nil
	end,
	desc = "Clear cached Beamer detection for unloaded buffers"
})

local CLASS_COMMAND = "\\documentclass"

local function class_name_at(trees, bufnr, row, col)
	class_query = class_query
		or ts.query.parse("latex", [[
		(class_include path: (curly_group_path path: (path) @class))
	]])
	for _, tree in ipairs(trees) do
		local node = tree:root():named_descendant_for_range(row, col, row, col + #CLASS_COMMAND)
		if node then
			local _, path = class_query:iter_captures(node, bufnr, row)()
			if path then
				return vim.trim(node_text(path, bufnr))
			end
		end
	end
end

---@return boolean beamer
---@return boolean no_class
local function detect_beamer(parser, bufnr)
	local count = api.nvim_buf_line_count(bufnr)
	local trees
	for start = 0, count - 1, 128 do
		local lines = api.nvim_buf_get_lines(bufnr, start, math.min(start + 128, count), false)
		for index, line in ipairs(lines) do
			local col = line:find(CLASS_COMMAND, 1, true)
			while col do
				trees = trees or (parser:is_valid(true) and parser:trees() or parser:parse())
				local class = class_name_at(trees, bufnr, start + index - 1, col - 1)
				if class then
					return class == "beamer", false
				end
				col = line:find(CLASS_COMMAND, col + #CLASS_COMMAND, true)
			end
		end
	end
	return false, trees == nil
end

local function in_beamer()
	local bufnr = api.nvim_get_current_buf()
	local override = vim.b[bufnr].math_snippets_beamer
	if type(override) == "boolean" then
		return override
	end
	if ts.language.get_lang(api.nvim_get_option_value("filetype", { buf = bufnr })) ~= "latex" then
		return false
	end
	local parser = ts.get_parser(bufnr, "latex")
	if not parser then
		return false
	end
	local tick = api.nvim_buf_get_changedtick(bufnr)
	local entry = beamer_cache[bufnr]
	if entry and entry.tick == tick and entry.parser == parser and (entry.no_class or parser:is_valid(true)) then
		return entry.result
	end
	local ok, result, no_class = pcall(detect_beamer, parser, bufnr)
	if not ok then
		vim.notify_once("nvim-math-snippets: Beamer detection failed: " .. tostring(result), vim.log.levels.WARN)
		return false
	end
	beamer_cache[bufnr] = { tick = tick, parser = parser, result = result, no_class = no_class }
	return result
end

local in_math = mkcond(function () return is_math(get_context()) end)

return {
	in_math = in_math,
	in_text = -in_math,
	in_align = mkcond(function () return get_context() == "align" end),
	in_bullets = mkcond(function () return get_context() == "bullets" end),
	in_tikzcd = mkcond(function () return get_context() == "tikzcd" end),
	in_beamer = mkcond(in_beamer)
}
