local triggers = require("math-snippets.triggers")
local tex = require("math-snippets.latex")

local pattern = triggers.pattern
local word_start = require("luasnip.extras.conditions.expand").word_trig_condition

local math_opts = { condition = tex.in_math, show_condition = tex.in_math }
local word_opts = { condition = word_start * tex.in_math, show_condition = tex.in_math }

local function capture_snippet(trig, name, max_len, body, context)
	context = context or {}
	context.trig, context.name, context.hidden = trig, name, true
	context.trigEngine, context.trigEngineOpts = pattern, { max_len = max_len }
	return s(context, body, context.wordTrig == false and math_opts or word_opts)
end

local function formatted(template)
	return f(function (_, snip)
		return template:format(unpack(snip.captures))
	end)
end

local function arrow_snippet(trig, name, command)
	return s({ trig = trig, name = name, wordTrig = false, hidden = true }, {
		d(1, function ()
			if tex.in_tikzcd() then
				return sn(nil, { t("\\ar["), i(1), t("," .. command .. "]") })
			end
			return sn(nil, { t("\\" .. command .. " ") })
		end)
	}, math_opts)
end

local autosnips = {
	capture_snippet(
		"O([A-NP-Za-z])", "local ring, structure sheaf", 2, formatted("\\mathcal{O}_{%s}"), { wordTrig = false }
	),

	s({ trig = "MK", name = "Mori-Kleiman cone", hidden = true }, { t("\\cNE("), i(1), t(")") }, word_opts),

	capture_snippet("([QRZ])P", "positive", 2, formatted("\\mathbb{%s}^{>0}"), { wordTrig = false }),
	capture_snippet("([QRZ])N", "negative", 2, formatted("\\mathbb{%s}^{<0}"), { wordTrig = false }),
	capture_snippet("([qr])le", "linearly equivalent", 3, f(function (_, snip)
		return "\\sim_{\\mathbb{" .. snip.captures[1]:upper() .. "}}"
	end), { wordTrig = false }),

	s({ trig = "\\varpii", name = "\\varpi_i", hidden = true }, { t("\\varpi_{i}") }, word_opts),
	s({ trig = "\\varphii", name = "\\varphi_i", hidden = true }, { t("\\varphi_{i}") }, word_opts),
	capture_snippet("\\([xX])ii", "\\xi_{i}", 4, formatted("\\%si_{i}")),
	capture_snippet("\\([pP])ii", "\\pi_{i}", 4, formatted("\\%si_{i}")),
	capture_snippet("\\([pP])hii", "\\phi_{i}", 5, formatted("\\%shi_{i}")),
	capture_snippet("\\([cC])hii", "\\chi_{i}", 5, formatted("\\%shi_{i}")),
	capture_snippet("\\([pP])sii", "\\psi_{i}", 5, formatted("\\%ssi_{i}")),

	capture_snippet("(%a)(%d)", "auto subscript 1", 2, formatted("%s_%s"), {
		desc = "Subscript with a single number.", wordTrig = false
	}),
	capture_snippet("(%a)_(%d%d)", "auto subscript 2", 4, formatted("%s_{%s}"), {
		desc = "Subscript with two numbers.", wordTrig = false
	}),
	capture_snippet("(%a)ii", "alph i", 3, formatted("%s_{i}"), { wordTrig = false }),
	capture_snippet("(%a)jj", "alph j", 3, formatted("%s_{j}"), { wordTrig = false }),
	capture_snippet("(%a)p(%d)", "x[n+1]", 3, formatted("%s_{n+%s}")),

	s(
		{ trig = "tss", name = "text subscript", wordTrig = false, hidden = true }, { t("_{\\mathrm{"), i(1), t("}}") },
		{ condition = tex.in_math }
	),

	s({ trig = "^^", name = "auto superscript", wordTrig = false, hidden = true }, fmta([[^{<>}<>]], { i(1), i(0) })),
	s({ trig = "__", name = "auto subscript", wordTrig = false, hidden = true }, fmta([[_{<>}<>]], { i(1), i(0) })),

	s({ trig = "**", name = "*", desc = "^{*}", docstring = "^{*}{0}", wordTrig = false }, t("^{*}"), math_opts),
	s({ trig = "nvs", name = "-1", desc = "^{-1}", docstring = "^{-1}{0}", wordTrig = false }, t("^{-1}"), math_opts),

	s({ trig = "->", name = "→", priority = 250, wordTrig = false, hidden = true }, t([[\to ]]), math_opts),
	s({ trig = "2>", name = "⇉", priority = 400, wordTrig = false, hidden = true }, t([[\rightrightarrows ]]), math_opts),
	s({ trig = "-->", name = "⟶", priority = 500, wordTrig = false, hidden = true }, t([[\longrightarrow ]]), math_opts),
	s({ trig = "<->", name = "↔", priority = 500, wordTrig = false, hidden = true }, t([[\leftrightarrow ]]), math_opts),

	s({ trig = "ar", name = "normal arrows", hidden = true }, { t("\\ar["), i(1), t("]") }, {
		condition = word_start * tex.in_tikzcd
	}),
	arrow_snippet("rmap", "rational map arrow", "dashrightarrow"),
	arrow_snippet("emb", "embedding map arrow", "hookrightarrow")
}

local symbols = {
	[";a"] = [[\alpha]],
	[";b"] = [[\beta]],
	[";c"] = [[\chi]],
	[";d"] = [[\delta]],
	[";e"] = [[\epsilon]],
	[";ve"] = [[\varepsilon]],
	[";f"] = [[\phi]],
	[";vf"] = [[\varphi]],
	[";g"] = [[\gamma]],
	[";h"] = [[\eta]],
	[";i"] = [[\iota]],
	[";k"] = [[\kappa]],
	[";l"] = [[\lambda]],
	[";m"] = [[\mu]],
	[";n"] = [[\nu]],
	[";p"] = [[\pi]],
	[";q"] = [[\theta]],
	[";r"] = [[\rho]],
	[";s"] = [[\sigma]],
	[";t"] = [[\tau]],
	[";w"] = [[\omega]],
	[";u"] = [[\upsilon]],
	[";x"] = [[\xi]],
	[";y"] = [[\psi]],
	[";z"] = [[\zeta]],
	[";D"] = [[\Delta]],
	[";F"] = [[\Phi]],
	[";G"] = [[\Gamma]],
	[";L"] = [[\Lambda]],
	[";P"] = [[\Pi]],
	[";Q"] = [[\Theta]],
	[";S"] = [[\Sigma]],
	[";U"] = [[\Upsilon]],
	[";W"] = [[\Omega]],
	[";X"] = [[\Xi]],
	[";Y"] = [[\Psi]],

	inn = [[\in ]],
	["!in"] = [[\not\in ]],
	[";A"] = [[\forall]],
	[";E"] = [[\exists]],
	["!="] = [[\neq ]],
	["<="] = [[\leq ]],
	[">="] = [[\geq ]],
	["<<"] = [[\ll ]],
	[">>"] = [[\gg ]],
	["~~"] = [[\sim ]],
	["~="] = [[\simeq ]],
	["=~"] = [[\cong ]],
	["::"] = [[\colon ]],
	[":="] = [[\coloneqq ]],
	["=:"] = [[\eqqcolon ]],
	["..."] = [[\dots]],
	["||"] = [[\mid ]],
	xx = [[\times]],
	op = [[\oplus]],
	ox = [[\otimes]],
	nabl = [[\nabla]],
	[";="] = [[\equiv ]],
	[";-"] = [[\setminus ]],
	[";6"] = [[\partial]],
	[";8"] = [[\infty]],
	[";."] = [[\cdot]],
	[";<"] = [[\langle]],
	[";>"] = [[\rangle]],
	AA = [[\mathbb{A}]],
	CC = [[\mathbb{C}]],
	DD = [[\mathbb{D}]],
	FF = [[\mathbb{F}]],
	GG = [[\mathbb{G}]],
	HH = [[\mathbb{H}]],
	NN = [[\mathbb{N}]],
	OO = [[\mathcal{O}]],
	PP = [[\mathbb{P}]],
	QQ = [[\mathbb{Q}]],
	RR = [[\mathbb{R}]],
	ZZ = [[\mathbb{Z}]],
	cc = [[\subset ]],
	cq = [[\subseteq ]],
	qq = [[\supset ]],
	qc = [[\supseteq ]],
	Nn = [[\cap ]],
	UU = [[\cup]],
	[";0"] = [[\emptyset]],
	["=>"] = [[\implies]],
	["=<"] = [[\impliedby]],
	["!>"] = [[\mapsto ]],
	iff = [[\iff ]],
	upar = [[\uparrow]],
	dnar = [[\downarrow]],
	dag = [[\dagger]],
	lll = [[\ell]],
	quad = [[\quad ]]
}

local operator_specs = {
	"arccos", "arcsin", "arctan", "ast", "cod", "coker", "cos", "cot", "csc", "deg", "det", "dim", "exp", "hom", "inf",
	"int", "ker", "log", "max", "min", "perp", "sec", "sin", "star", "tan", "Gr", "Quot"
}

local endings = {}
local function index_symbol(trig, blocked)
	local node = endings
	for pos = #trig, 1, -1 do
		local byte = trig:byte(pos)
		node[byte] = node[byte] or {}
		node = node[byte]
	end
	node.trigger, node.blocked = trig, blocked
end

local slash = triggers.class_bytes("\\")
for trig, command in pairs(symbols) do
	index_symbol(trig, vim.startswith(command, "\\" .. trig) and slash)
end

local word_or_slash = triggers.class_bytes("[\\%w_]")
for _, name in ipairs(operator_specs) do
	symbols[name] = "\\" .. name
	index_symbol(name, word_or_slash)
end

local function symbol_trigger()
	return function (line)
		local node, match = endings, nil
		for pos = #line, 1, -1 do
			node = node[line:byte(pos)]
			if not node then
				break
			end
			if node.trigger and not (node.blocked and node.blocked[line:byte(pos - 1)]) then
				match = node.trigger
			end
		end
		if match then
			return match, {}
		end
	end
end

table.insert(autosnips, s({
	trig = "symbols",
	name = "symbols",
	desc = "Greek letters, relations, arrows and operator names",
	docTrig = ";a",
	trigEngine = symbol_trigger,
	wordTrig = false,
	hidden = true
}, f(function (_, snip)
	return symbols[snip.trigger]
end), math_opts))

return nil, autosnips
