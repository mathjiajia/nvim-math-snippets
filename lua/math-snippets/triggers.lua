local function gate(last, match, previous)
	jit.off(match)
	return function (line)
		if last[line:byte(-1)] and (not previous or previous[line:byte(-2)]) then
			return match(line)
		end
	end
end

local function matched(line, first, _, ...)
	if first then
		return line:sub(first), { ... }
	end
end

local function search(trig, max_len)
	local anchored = trig .. "$"
	if not max_len then
		return function (line) return matched(line, line:find(anchored)) end
	end
	if trig:find("%f", 1, true) or trig:find("()", 1, true) then
		return function (line)
			local suffix = line:sub(math.max(1, #line - max_len + 1))
			return matched(suffix, suffix:find(anchored))
		end
	end
	return function (line)
		local first = math.max(1, #line - max_len + 1)
		return matched(line, line:find(anchored, first))
	end
end

local function final_classes(trig)
	if trig:find("%%[bf%d]") then
		return nil
	end
	local last, previous
	local pos = trig:sub(1, 1) == "^" and 2 or 1
	while pos <= #trig do
		local stop = pos
		local char = trig:sub(pos, pos)
		if char == "%" then
			stop = pos + 1
		elseif char == "[" then
			stop = pos + (trig:sub(pos + 1, pos + 1) == "^" and 2 or 1)
			repeat
				stop = stop + (trig:sub(stop, stop) == "%" and 2 or 1)
			until stop > #trig or trig:sub(stop, stop) == "]"
		end
		local item = trig:sub(pos, stop)
		if item:find("^[*+?-]$") then
			last, previous = nil, nil
		elseif item ~= "(" and item ~= ")" then
			last, previous = item, last
		end
		pos = stop + 1
	end
	return last, previous
end

local bytes_by_class = {}

local function class_bytes(class)
	local bytes = bytes_by_class[class]
	if bytes then
		return bytes
	end
	bytes = {}
	if #class == 1 and class ~= "." then
		bytes[class:byte()] = true
	else
		local single = "^" .. class .. "$"
		for byte = 0, 255 do
			if string.char(byte):find(single) then
				bytes[byte] = true
			end
		end
	end
	bytes_by_class[class] = bytes
	return bytes
end

local function pattern(trig, opts)
	local find = search(trig, opts and opts.max_len)
	local last, previous = final_classes(trig)
	if not last then
		jit.off(find)
		return find
	end
	return gate(class_bytes(last), find, previous and class_bytes(previous))
end

return { class_bytes = class_bytes, gate = gate, matched = matched, pattern = pattern }
