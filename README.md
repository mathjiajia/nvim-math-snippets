# nvim-math-snippets

This plugin provides [LuaSnip][luasnip] snippets for TeX, Markdown, Python,
Git commits, and TODO comments. It targets Neovim 0.13 and LuaSnip 2.5.

## Setup

With [lazy.nvim][lazy], enable autosnippets and load the collection as follows.

```lua
{
    "L3MON4D3/LuaSnip",
    dependencies = { "mathjiajia/nvim-math-snippets" },
    config = function()
        require("luasnip").setup({
            update_events = "TextChanged,TextChangedI",
            enable_autosnippets = true,
        })
        require("luasnip.loaders.from_lua").lazy_load({})
    end,
}
```

You can use all snippets without `jsregexp`. If you have `blink.cmp`, the
`eqref` snippet opens LSP completion.

To wrap selected text, set `cut_selection_keys` in LuaSnip. Use that mapping
in Visual mode to store the selection in `LS_SELECT_RAW` for the next snippet.

## TeX snippets

| File | Contents |
| --- | --- |
| [structure.lua](luasnippets/tex/structure.lua) | Headings, theorem/proof environments, lists, Beamer, equations, matrices, cases, and diagram blocks |
| [text.lua](luasnippets/tex/text.lua) | Prose abbreviations, text styles, paragraphs, labels, citations, and references |
| [symbols.lua](luasnippets/tex/symbols.lua) | Greek letters, relations, named operators, arrows, subscripts, and superscripts |
| [expressions.lua](luasnippets/tex/expressions.lua) | Fractions, limits, sums/products, sequences, cohomology, delimiters, and commands around selections or preceding expressions |
| [inline_math.lua](luasnippets/tex/inline_math.lua) | Inline math, automatic wrapping of variables, and spacing after math |

LuaSnip loads the files in `luasnippets/tex/` directly. The shared helpers in
`lua/math-snippets/` check the cursor context and match triggers.

LuaSnip checks autosnippets on each keystroke. Word triggers check the word
boundary before asking Tree-sitter for the LaTeX context. The pattern matcher
checks the last one or two bytes when the pattern has a predictable ending.
Bounded patterns search the end of the line. Patterns with frontiers or position
captures use a separate substring so the start position counts as a boundary.
The inline math rules share one scan of the last token and trailing whitespace.

One hidden autosnippet matches Greek letters, operator names, and most fixed
symbols. It scans backward and uses the longest valid trigger. The hidden arrows
`->`, `2>`, `-->`, and `<->` have lower priorities so your snippets can override them.

## General conditions

`require("math-snippets.conditions")` provides conditions shared by filetypes:

| Condition | When it matches |
| --- | --- |
| `on_top` | The cursor is in the first three lines |
| `show_line_begin` | Completion appears when at most one token precedes the cursor on the line |

## LaTeX conditions

`require("math-snippets.latex")` provides composable LuaSnip conditions for the
cursor's LaTeX context:

| Condition    | When it matches                                                                              |
| ------------ | -------------------------------------------------------------------------------------------- |
| `in_math`    | Inline/display math, math environments, matrices, cases, `tikzcd`, and `\ensuremath{...}`    |
| `in_text`    | The complement of `in_math`, including when no parser is available                           |
| `in_align`   | Math in environment names containing `align`, `array`, `matrix`, or `case`, or named `split` |
| `in_bullets` | Text in environment names containing `itemize`, `enumerate`, or `description`                |
| `in_tikzcd`  | Math in a `tikzcd` environment                                                               |

The innermost scope determines the mode. For example, `\text{...}` switches
to text inside a formula. A formula inside that argument switches back to math.
Closing an argument, formula, or environment restores the enclosing mode.

Commands switch to text if their names contain `text`, `emph`, `operatorname`,
or `tag`, or end in `box`. The same rule applies to `SI`, `si`, `qty`, `unit`,
and `num`. The commands `textcolor` and `textwidth` preserve the current mode.
You can use math snippets inside `\boxed{...}` in math mode.

Only `in_text` matches in comments, verbatim regions, code, labels, citation
keys, paths, and environment names. This includes `\zlabel` and `\zcref`,
array column specifications, and column counts for `alignat` and `alignedat`.
Explicit math works in theorem titles and citation notes.

Environment names can span lines. The matcher recognizes starred forms and
custom names that contain the strings in the table or `math`, `equation`,
`multline`, `gather`, or `tikzcd`. The `subequations` wrapper preserves the
current mode. The `in_align` snippets insert `&`, so they skip `gather`,
`gathered`, and `multline`. To change the naming rules, edit
`lua/math-snippets/latex.lua`. The plugin does not expand TeX macros.

### Tree-sitter setup

Install the `latex` parser. For math in Markdown, install `markdown` and
`markdown_inline` and their injection queries. With the
[`nvim-treesitter` main branch][treesitter], run

```lua
require("nvim-treesitter").install({ "latex", "markdown", "markdown_inline" })
```

Run `:TSUpdate` when you update `nvim-treesitter`. Other parser managers work
if Neovim maps your TeX filetypes, such as `tex` and `plaintex`, to `latex`.

The plugin uses [Neovim's Tree-sitter API][treesitter-api] with or without
highlighting. It checks the host parser for injected LaTeX and skips injected
comments. Conditions share a result until the buffer changes, the cursor moves,
or the parser becomes invalid. A cursor move reuses the tree if the new row
and its injections are valid.

When the plugin needs to parse, it parses synchronously. It requests injections
for the cursor line and, if highlighting is active, for every window that shows
the buffer in the current tab.

If the parser is missing or detection fails, only `in_text` returns true.
The plugin warns once per distinct error and retries on the next call.
An unfinished formula counts as math if Tree-sitter finds a math node with
a missing closing delimiter. An unmatched `\begin` may produce only an
`ERROR` node until you complete the environment.

## Beamer snippets

The `bfr` and `bbl` snippets use `require("math-snippets.latex").in_beamer`.
It checks whether the first `\documentclass` declaration in the current buffer
names `beamer`. It accepts options, multiline declarations, and declarations
inside commands. It does not follow included files or class inheritance.

For an included file or a custom class, set `vim.b.math_snippets_beamer` to
`true` to enable Beamer snippets or `false` to disable them. Set it to `nil`
to restore automatic detection.

Automatic detection returns false if the filetype does not map to `latex`,
the parser is missing, or the buffer has no declaration. It skips parsing
when the buffer contains no literal `\documentclass`.

The plugin caches the result until the buffer changes or unloads. Parser
invalidation also clears results that required parsing. If detection fails,
the plugin warns once and retries on the next call.

## Tests

Git ignores the local `tests/` directory. If you need the older suites, restore
them with this command.

```sh
git archive 27ff3dc tests | tar -x
```

The restored suites predate the shared `symbols` snippet. Five checks in
`tests/snippets.lua` and the `sin` case in `tests/benchmark.lua` look up symbols
such as `sin` as separate snippets, and fail until they use the snippet named
`symbols` instead.

Run all correctness suites from the repository root with LuaSnip and the
LaTeX/Lua/Markdown parsers and queries installed:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua
```

The runner discovers the installed dependency roots, then passes explicit runtime
paths to fresh processes for the condition, snippet, and integration suites.
The runner skips user configuration and plugin startup. It stores state, cache,
data, and logs in a temporary directory. To specify dependency paths,
repeat `--runtimepath` for LuaSnip, parsers, and queries:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua \
  --runtimepath /path/to/LuaSnip \
  --runtimepath /path/to/parser-runtime \
  --runtimepath /path/to/query-runtime
```

Record or replay the dependency environment:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua --record /tmp/math-snippets-env.json
nvim --headless -u NONE -i NONE -l tests/run.lua --environment /tmp/math-snippets-env.json
```

The JSON report records the Neovim executable/version, LuaSnip source/version when
available, parser revisions/ABIs, runtime and Lua package paths, and SHA-256
fingerprints of dependency files. Replay uses the recorded executable and absolute
paths, which must still exist. It verifies file contents, symlink targets, and the
dependency inventory before running tests, including optional `jsregexp` artifacts
when installed. File fingerprints identify dependencies that lack version metadata.

The suites check parser contexts, snippet expansion, and real input in an
embedded Neovim instance. Input failures report the expected state and recent
events.

For an individual suite, replace `tests/run.lua` in the headless command with
`tests/latex.lua`, `tests/snippets.lua`, or `tests/integration.lua`, with the same
dependencies on `runtimepath`.

Benchmark TeX autosnippet matching, optionally comparing the working tree with a
Git revision:

```sh
nvim --headless -u NONE -i NONE -l tests/run.lua --benchmark
nvim --headless -u NONE -i NONE -l tests/run.lua --benchmark 8abb907
```

The benchmark measures unmatched prose, long whitespace and digit sequences,
successful math triggers, and Beamer detection. The edit cases include buffer
changes and parsing in a 900-line buffer. The math edit case uses highlighting.

Each result is the median of five rounds after warmup. Comparisons alternate
the version order. The benchmark checks matches and parser invalidation outside
the timed operations. It excludes expansion and redraw and sets no time limits.
Older revisions with ECMA triggers require `jsregexp`. To skip the correctness
suites, run `tests/benchmark.lua` with an optional baseline revision.

## Acknowledgements

[luasnip-latex-snippets.nvim](https://github.com/evesdropper/luasnip-latex-snippets.nvim)
and [latex-snippets](https://github.com/gillescastel/latex-snippets) inspired this collection.

The selection helper in `luasnippets/tex/expressions.lua` adapts the example in
[ejmastnak's LuaSnip guide](https://ejmastnak.com/tutorials/vim-latex/luasnip/).

[lazy]: https://github.com/folke/lazy.nvim
[luasnip]: https://github.com/L3MON4D3/LuaSnip
[treesitter-api]: https://neovim.io/doc/user/treesitter/
[treesitter]: https://github.com/nvim-treesitter/nvim-treesitter/tree/main
