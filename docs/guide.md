# carve.vim

Vim and Neovim support for the [Carve](https://github.com/markup-carve/carve) markup language
(`*.crv`).

One repository, two highlighting layers:

- **Classic regex syntax** (`syntax/carve.vim`): works in classic Vim and in
  Neovim with no extra setup, no parser to compile. Maps Carve constructs to
  standard highlight groups so any colorscheme looks sensible.
- **Tree-sitter** (Neovim only, optional): richer, parser-driven highlighting
  plus folds, indents, language injections and text objects, using the queries
  bundled under `queries/carve/`. Requires the `carve` tree-sitter parser.

The regex layer is the always-on baseline. The tree-sitter layer is a strict
upgrade for Neovim users who install the parser.

This branch follows Carve 0.2; see [Carve 0.2](#carve-02) for what changed
from 0.1.

## What you get

- Filetype detection for `*.crv`.
- Syntax highlighting for `=` and `#` headings, inline emphasis (`/italic/`,
  `*bold*`, `/*bold italic*/`, `{^sup^}`, `{,sub,}`, `` `code` ``) and the
  braced forms (`{*bold*}`, `{/italic/}`, `{_under_}`, `{~strike~}`,
  `{=mark=}`; underline, strike and highlight have only these), links, autolinks, images in all three
  forms (`![alt](src)`, `![alt][ref]`, `![alt][]`), cross-refs, references,
  footnotes, lists and task items, blockquotes and captions, fenced code (with
  language, `"Header"`, `[Label]`), raw passthrough blocks (` ```=html `), divs
  and admonitions, line blocks (`::: |`) and local hard-break blocks
  (`::: \`), block/inline attributes, tables (with braced cell alignment
  `|={>} a |`), thematic breaks (`***`), math (inline `$\`..\``, display
  `$$\`..\``, ` ```math `), frontmatter, comments (`%%`, `%%% ... %%%`,
  `{% ... %}`), mentions, tags, smart typography, CriticMarkup, snippet
  definitions and uses (`{$name}: value`, `{{ $name }}`), and the reserved
  include directive (`{{ path #section @opt:value }}`).
- Fenced code in a listed language is highlighted as that language (see
  `g:carve_fenced_languages` below). A fence closes only on its own character,
  at least as long as its opener, so a four-backtick fence can hold a
  three-backtick sample.
- A verbatim payload stays verbatim: nothing inside a code block, raw block,
  code span, inline literal, math span or comment is highlighted as markup.
- A bare delimiter never pairs across a link destination, an image source or
  an autolink (PART 9 §9 E2a), so `/see [x](http://a.b/c/) now/` is one
  italic run. Vim patterns cannot recurse, which leaves four limits: a
  destination with parentheses three deep, a link label with brackets three
  deep, a label holding a code span with `]`, and an email autolink with a
  non-ASCII character are not recognized, so a delimiter inside one can still
  close the run.
- A bare delimiter needs a word boundary outside it, so `snake_case_name`,
  `a/b/c` and `2*3*4` stay literal. A run with its own delimiter between two
  letters or digits is text too, as in `/usr/bin/`. A run, and a single-backtick code span,
  may cross one line break.
- Block context follows the engine where a line-based highlighter can see it:
  only a code fence, a `:::` fence, a `%%%` comment fence, a table row and a
  `***` break end a paragraph, so a heading, quote, list marker, attribute
  line, definition, term or `^ ` line after paragraph text stays prose. A
  caption is colored only directly below a block that takes one (table, code
  block, quote, image or display math line, figure group), and headings, list
  markers, definitions, tables, container fences and fenced code are
  recognized inside `> ` quotes. A comment block in a quote is colored when its
  closing fence follows within 100 lines. The same blocks are recognized directly behind
  a list marker (`- - a`, `- = H`, `- | a |`), behind the `:` of a description
  and behind the label of a footnote definition. An indented heading is colored below a blank
  line, an attribute or comment line, the end of a block, or another indented
  heading that does not stand further left. An indented line below a heading continues it. Frontmatter
  without a closing `---` runs to the end of the file, and so does a block with
  a format name (`--- yaml`) further down, which needs a blank or an attribute
  line above it. Not covered: such a line inside a `:::` container (it is text
  there but colored), a caption below a `::: >` fenced quote, a
  heading, quote or list after an indented paragraph line, a list or heading in a
  quote whose paragraph began one quote level deeper, and an inline attribute block at the
  start of a lazy line (it is colored too).
- A `^` or `<` alone in a cell has the span mark color where it joins the cell above
  it or on its left. In the first column, the first row or the first row of the
  body it is text. The number of cells in the row above is not compared. In a
  table cell with more than 200 stars, slashes or code spans the emphasis stays
  plain, which keeps long rows fast. In a row of 5,000 bytes or more, a `^` always has
  the span mark color.
- After a jump the highlighting is worked out from about 75 lines above the
  screen, which keeps jumps in large files fast.
  Inside a longer code block, the fences further down show that the text is code.
  It then has the plain code color, without the colors of its language, and a
  caption directly below it stays uncolored. Not recognized are a comment, metadata or
  line block that began further up, a code block that goes on for more than 200,000
  characters (in a quote: 500 lines, or a quote more than three levels deep), and the
  last code block of a file or quote if a blank line stands in front of its closing
  fence. Run `:syntax sync fromstart` for exact colors.
- `commentstring=%% %s` and a minimal list/quote indent for new lines. `=` leaves
  existing lines as they are, because indentation is structure in Carve.
- Optional concealing (`let g:carve_conceal = 1`) and section folding
  (`let g:carve_folding = 1`).
- Optional language-server support via
  [carve-lsp](https://github.com/markup-carve/carve-lsp) (Neovim): diagnostics,
  hover, completion, go-to-definition, workspace-wide rename, find-references,
  code actions and formatting.

## Install

### vim-plug (Vim or Neovim)

```vim
Plug 'markup-carve/vim-carve'
```

### lazy.nvim (Neovim)

```lua
{
  'markup-carve/vim-carve',
  ft = { 'carve' },
  config = function()
    require('carve').setup()
  end,
}
```

### packer.nvim (Neovim)

```lua
use {
  'markup-carve/vim-carve',
  config = function()
    require('carve').setup()
  end,
}
```

### Manual

```sh
git clone https://github.com/markup-carve/vim-carve ~/.vim/pack/plugins/start/carve.vim
# Neovim:
git clone https://github.com/markup-carve/vim-carve \
  ~/.local/share/nvim/site/pack/plugins/start/carve.vim
```

That is all you need for the classic regex syntax in either editor.

## Language server (Neovim)

The regex syntax and the tree-sitter queries both describe the document's
SHAPE. The language server knows what its identifiers MEAN: which `[^note]` has
no definition, which `</#id>` cross-reference points at nothing, and that
`**bold**` is a Markdown habit that renders as two literal asterisks in Carve.
No highlighting rule can answer those.

Install the server, then opt in:

```bash
npm i -g @markup-carve/carve-lsp
```

```lua
require('carve.lsp').setup()
```

Nothing starts on its own - attaching a server spawns a process, and that is
your decision rather than a side effect of installing a syntax plugin. If the
server is not on `PATH`, `setup()` is a no-op that returns a reason instead of
erroring, so a config that calls it stays valid on a machine without it.

Three attach paths are tried in order, so this works on Neovim 0.8 through
current, with or without nvim-lspconfig:

| Path | When |
| ---- | ---- |
| `vim.lsp.config` + `vim.lsp.enable` | Neovim 0.11+ |
| nvim-lspconfig | when it is installed |
| a `FileType` autocmd calling `vim.lsp.start` | always; no dependency |

`setup()` returns which one it used (`'builtin'`, `'lspconfig'`, `'autocmd'`),
or `nil` plus a reason.

The workspace root is found by walking up for `.git`. That matters rather than
being a detail: rename, find-references and go-to-definition are workspace-wide,
so renaming a heading id updates every reference pointing at it - and a server
rooted at the file's own directory would silently narrow that to one folder.

Options, all optional:

```lua
require('carve.lsp').setup({
  cmd = { 'carve-lsp', '--stdio' },   -- the server command
  filetypes = { 'carve', 'crv' },     -- what to attach to
  root_markers = { '.git' },          -- how the workspace root is found
  settings = {},                      -- server settings; see carve-lsp's README
  single_file_support = true,         -- attach outside a project too
  on_attach = function(client, bufnr) -- your keymaps
  end,
})
```

`require('carve.lsp').defaults()` returns the table above, for building your own
config from it instead of calling `setup()`.

### Lint rules

From Carve 0.2.3 eight style rules are off by default:
`block-opener-overindented`, `fence-closer-indented`,
`figure-group-single-panel`, `heading-marker-mixed`,
`list-item-block-overindented`, `plus-attach`, `slash-emphasis-across-lines`
and `table-column-arity`. Turn one on, or change the severity of any other
rule, with carve-lsp's `severities` setting. Any value but `"off"` turns an
opt-in rule on; `"off"` turns a rule off:

```lua
require('carve.lsp').setup({
  settings = {
    severities = {
      ['heading-marker-mixed'] = 'warning',
      ['slash-emphasis-across-lines'] = 'hint',
      ['table-row-cell-count'] = 'off',
    },
  },
})
```

The setting is sent as `carve.severities`; carve-lsp's guide lists the
diagnostic codes. The CLI takes the same choice per run:
`carve lint --rules '{"heading-marker-mixed":"on"}' notes.crv`.

## Exporting to Markdown, HTML or PDF (Neovim)

Export comes from carve-lsp, so it needs the language server set up as above.
Classic Vim and a Neovim without the server have no export. carve-lsp offers
three source actions on a `.crv` buffer:

| Action | Writes |
| ------ | ------ |
| **Export as Markdown** | `notes.md` next to `notes.crv` |
| **Export as HTML** | `notes.html` next to `notes.crv` |
| **Export as PDF** | `notes.pdf` next to `notes.crv` |

Pick one with `:lua vim.lsp.buf.code_action()` (mapped to `gra` from Neovim
0.11). The Markdown and HTML exports are applied as an edit to a new buffer
while the `.crv` buffer stays current, so switch to the new buffer before `:w`
or write both with `:wall`.

**Export as PDF** is run by the server, which writes the file itself. It uses
`crv2pdf` from [carve-pdf](https://github.com/markup-carve/carve-pdf) when that
is on `PATH` (clone it and run `make install`); that gives the better page
layout. Otherwise it prints the rendered HTML with an installed Chrome,
Chromium or Edge in headless mode. Neither tool comes with carve-lsp. To point
at a specific executable, set `pdf` in the `settings` option; it is sent to the
server as `carve.pdf`:

```lua
require('carve.lsp').setup({
  settings = {
    pdf = { crv2pdfPath = '/path/to/crv2pdf', browserPath = '/path/to/chromium' },
  },
})
```

Set only the key you need: a configured `crv2pdfPath` is always used, and
`browserPath` applies only when no `crv2pdf` is found. A failed export shows
the tool's error output.

## Importing Markdown, HTML, Djot or BBCode (Neovim)

`:CarveImport [file]` converts a file to Carve with `carve import --from` and writes
the result next to it with a `.crv` extension (`notes.md` becomes `notes.crv`),
then opens it.

- Without an argument it converts the current buffer's file.
- A file name is taken literally: `%`, `#`, `*` and `$NAME` have no special meaning.
  Only a leading `~/` stands for the home folder.
- The source format follows the extension (`.md`, `.markdown`, `.html`,
  `.htm`, `.djot`, `.bbcode` and a few more); for anything else it asks.
  Markdown is read as GitHub writes it (`--from gfm`), with tables, task lists,
  footnotes and alerts.
- If the `.crv` file already exists it asks before overwriting;
  `:CarveImport!` overwrites without asking.
- When the CLI fails or prints nothing, the error is shown as a message and
  no `.crv` file is written. A source buffer with unsaved changes is refused.

It needs a Carve 0.2 CLI (see [Carve 0.2](#carve-02)). Set `g:carve_command`
if it is not on `PATH` as `carve`; a list is accepted too, for a command that
takes arguments of its own. From Lua:

```lua
require('carve.import').import('notes.md', { format = 'gfm', force = true })
```

## Tree-sitter (Neovim)

The tree-sitter grammar lives in
[tree-sitter-carve](https://github.com/markup-carve/tree-sitter-carve) and must
be compiled per platform. The Carve 0.2 grammar is the repository root on the
`main` branch. There are two supported routes.

### Route 1: nvim-treesitter (recommended)

`require('carve').setup()` registers a parser config so you can install and use
the parser the normal way:

```lua
require('carve').setup()
-- then, once:
-- :TSInstall carve
```

After install, restart Neovim: it loads the compiled `parser/carve.so` and
applies the bundled queries to the `carve` filetype. A parser compiled from the
0.1 grammar reads Carve 0.1; run `:TSInstall carve` again.

This route uses the parser-config API of nvim-treesitter's `master` branch
(`require('nvim-treesitter.parsers').get_parser_configs()`). The config
compiles `src/parser.c` and `src/scanner.c` from the repository root and pins the
grammar with `revision`. The rewritten `main` branch of nvim-treesitter has no
`get_parser_configs()`, so there `setup()` registers nothing; use Route 2.

### Route 2: a pre-compiled parser

If you already built the parser (for example with `tree-sitter build` in
tree-sitter-carve), point `setup()` at it. No nvim-treesitter required:

```lua
require('carve').setup({
  parser_path = '/path/to/carve.so',
})
-- start tree-sitter highlighting for the current buffer:
-- :lua require('carve').start()
```

This calls `vim.treesitter.language.add('carve', { path = ... })`
and maps the `carve` filetype to the `carve` language.

### Bundled queries

`queries/carve/*.scm` are copied from tree-sitter-carve's `queries/`, apart from
the deltas below, and are not edited here: `highlights.scm`, `folds.scm`, `indents.scm`,
`injections.scm`, `locals.scm`, `textobjects.scm`, `context.scm`.

Two deliberate deltas in `injections.scm`, both backed by `plugin/carve.lua`:

- The `code_block` pattern resolves the fence's info string with a
  `carve-set-lang-from-info-string!` directive. It maps what people type (`js`,
  `py`, `sh`, `yml`) through Vim's filetype detection, so a ```` ```js ```` fence
  injects the `javascript` parser.
- Every other document-named language is guarded by a `carve-injectable?`
  predicate. On Neovim below 0.10 Carve is never injected into Carve (neither by
  the predicate nor by the directive, which checks the resolved name, so `crv`
  counts too), because 0.9 segfaults on that self-injection; such a fence stays
  plain text there.

Both are recorded in `tools/query-deltas/injections.scm.diff`, and the drift
check requires the file to differ from upstream by exactly that.

One delta in `highlights.scm`, recorded in `tools/query-deltas/highlights.scm.diff`:
the heading-level patterns also take the spaces in front of an indented marker.

`install_revision` (below) is pinned to the tree-sitter-carve release tag
these were copied from, so `:TSInstall carve` compiles a grammar that matches
them. Bump both together whenever the queries are re-copied - an unpinned
`main` would let the compiled grammar and the bundled queries drift apart
silently.

A parser built before the pinned tag cannot load the bundled highlights query.
`setup()` checks for that and warns; run `:TSInstall carve` (or rebuild
`carve.so` at the tag) and restart Neovim. The check probes the node type
`required_node` in `lua/carve/init.lua`; bump it when a re-copy names a newer
node.

Five checks keep that honest. `tools/check-query-drift.sh` proves the copies
still match tree-sitter-carve at the pinned release, and
`tests/run-treesitter-captures.sh` reads what those queries actually capture
from that grammar - the only check here that can notice a pin left behind, since
a stale one matches its own queries perfectly. `tests/run-nvim-injection-tests.sh`
runs `injections.scm` inside Neovim (`NVIM_BIN` picks the binary) and
compiles every bundled query against the pinned parser, and
`tests/run-nvim-highlight-captures.sh` checks what `highlights.scm` captures
there: heading levels, table header and data cells, signs, and the attribute
blocks of openers, table rows and inline elements.
`tests/run-install-info-build.sh`
compiles the grammar from exactly the `install_info.files` list that
`:TSInstall carve` uses and loads the result, so a missing source file fails CI.

## Carve 0.2

This branch reads Carve 0.2. The spec's `spec/0.2/UPGRADING.md` lists every
source change; these are the ones the highlighting shows:

- `=` headings sit beside `#` headings.
- Only a code fence, a `:::` container, a `%%%` comment fence, a table row and
  a `***` break end a paragraph. A heading, quote, attribute line, definition
  or term directly under text is part of the text, and a `%%` comment line
  does not end the paragraph.
- `---`, `___` and spaced runs such as `* * *` are no thematic breaks, and a
  `~~~` run opens no fence.
- A bare `_x_`, `~x~` or `=x=` is text; write `{_x_}`, `{~x~}` or `{=x=}`.
  `{~old~>new~}` is a strike of `old~>new`, not a substitution.
- A lone `+` line, a `+` bullet and a grid table border are text. The `+`
  table continuation row stays.
- A GFM separator row is an ordinary table row, and a glued `|=>` or `|=~` is
  cell text; alignment goes in braces (`|={>}`).
- A caption sits directly below its block, with no blank line between.
- `:CarveImport` runs `carve import --from FORMAT FILE`; 0.1's
  `carve migrate` is gone.

`:CarveImport` needs a Carve 0.2 `carve` CLI:

```sh
npm i -g @markup-carve/carve@^0.2
```

The Carve CLI 0.2.4 needs Node.js 20.19 or later.

The language server for 0.2 is carve-lsp 0.2
(`npm i -g @markup-carve/carve-lsp@^0.2`).

## Configuration

| Global                | Default | Effect                                  |
|-----------------------|---------|-----------------------------------------|
| `g:carve_conceal`     | `0`     | `conceallevel=2` to hide markup delims. |
| `g:carve_folding`     | `0`     | Fold by heading level (`=` or `#`).     |
| `g:carve_command`     | `'carve'` | CLI used by `:CarveImport` (string or list). |

`g:carve_fenced_languages` lists the fence tags whose body gets that language's
Vim syntax, as `tag` or `tag=syntax` (the same shape as vim-markdown's
`g:markdown_fenced_languages`). A tag is skipped when no `syntax/<name>.vim`
is on the runtimepath. CSV and TSV fences have built-in highlighting for
separators, quoted fields and unquoted fields (each field is highlighted as `Identifier`, quoted ones as `String`). Each entry loads a syntax file per buffer, so the
default is short:

```vim
let g:carve_fenced_languages = ['bash=sh', 'diff', 'javascript',
      \ 'js=javascript', 'json', 'php', 'py=python', 'python', 'sh',
      \ 'ts=typescript', 'typescript', 'yaml', 'yml=yaml']
" add more, or [] to embed nothing
```

`setup()` options (Neovim tree-sitter):

| Option              | Default                                    | Effect                                                |
|---------------------|---------------------------------------------|------------------------------------------------------|
| `parser_path`       | `nil`                                       | Register a pre-compiled parser directly.              |
| `install_url`       | tree-sitter-carve repo                      | URL for `:TSInstall carve`.                           |
| `install_revision`  | the release tag in `lua/carve/init.lua`     | Revision to install, pinned to the bundled queries.   |
| `install_location`  | `nil` (the repository root)                 | The grammar's directory in the tree-sitter-carve repo. |
| `register_filetype` | `true`                                      | Map `carve` filetype to `carve` lang.                 |

## License

The bundled queries are derived from tree-sitter-carve (also MIT);
third-party attribution is in [NOTICE](../NOTICE).
