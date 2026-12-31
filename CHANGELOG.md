# Changelog

All notable changes to vim-carve are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Releases before 0.1.6 are described on the
[releases page](https://github.com/markup-carve/vim-carve/releases).

## [Unreleased]

## [0.2.3] - 2026-12-31

### Fixes

- `gg=G` keeps the indentation of list items, code blocks and frontmatter instead of nesting items into each other (#132).
- `:CarveImport` takes file names with special characters literally, also from completion. `%`, `#` and `$NAME` are no longer expanded, a leading `~/` still is (#152).
- `:CarveImport` no longer overwrites a file named like its temporary file, and unsaved changes in a buffer with a similar name no longer block an import (#135).
- `g:carve_folding` folds sections with `=` headings too (#134).
- Neovim below 0.10 no longer injects Carve into raw inline `{=carve}`, and a buffer without a name does not start the language server outside a project when `single_file_support` is off (#133).
- Code fences, comments and line blocks close where Carve closes them, also behind list markers, `:` descriptions, footnote labels and in quotes. A wrong closer no longer colors the rest of the file (#136, #142, #146, #150).
- Code, math and raw inline spans close at a backtick run of the same length, and a `$$` without a closer stays within its paragraph (#137, #141).
- Table rows with attributes or a comment behind the last pipe are rows again, and styles stay in their cell. `|=` marks a header only where Carve reads one, and a `^` or `<` that joins no cell is text (#138, #143, #150).
- Ordered markers and task boxes are recognized by the same rules as in Carve, so `A. Smith` is text and `a. item` a list (#139).
- A heading directly below an include or a run of attribute blocks is colored (#140).
- After a jump into a code block of more than a thousand lines, the text below the block keeps its colors (#146).
- Tags and mentions are colored behind any sign that is not a letter or digit, and not inside literal text or attribute values (#150).

### Improvements

- `:CarveImport` reads Markdown with the GitHub additions, so pipe tables, task lists, footnotes and alerts arrive as such instead of as text (#152).
- Quote markers, the `:` below a term, the `+` of a continued table row, span marks and span brackets have their own colors, and so do attribute blocks in every place Carve accepts them (#148).
- Italic text is visible in color schemes that define no `Italic` group (#148).
- Neovim colors the `{table}` key above an include and on a CSV or TSV fence opener as a reserved key (#147).
- The Neovim parser pin moves to tree-sitter-carve 0.2.3, which colors attributes behind inline elements and table rows, and the signs `(tm)` and `+-`. Run `:TSInstall carve` again and restart Neovim (#151).

**Full Changelog**: https://github.com/markup-carve/vim-carve/compare/0.2.2...0.2.3

## [0.2.2] - 2026-12-19

### Fixes

- A fence-shaped line inside a longer code fence stays payload instead of taking the opener colors (#122, #124).
- An info string with a backtick, or a language behind two spaces, no longer opens a fenced language (#122).
- Inside a figure, a nested div or a code fence keeps its own closing fence, so the figure still closes and its caption is highlighted (#129).
- An unfinished string in a fenced language such as PHP no longer runs past the closing fence into the Carve text below (#129).
- Neovim tree-sitter highlighting works again: headings no longer raise `E866: (NFA regexp) Misplaced =`, and table data cells no longer get the heading color. The parser pin moves to tree-sitter-carve 0.2.2 (#130).

### Improvements

- Classic Vim colors the attribute block that ends a code fence or div opener in Carve 0.2.3, and a glued language such as ` ```js{.x} ` gets its fenced syntax (#122).
- The guide shows how to turn on the style lint rules Carve 0.2.3 leaves off, through carve-lsp's `severities` setting (#127).

**Full Changelog**: https://github.com/markup-carve/vim-carve/compare/0.2.1...0.2.2

## [0.2.1] - 2026-12-12

- Classic Vim colors the twelve complete arrow runs and exact comparison signs, leaving rejected long shafts and compound signs as text (#119).
- The Neovim parser pin and bundled query move to the merged tree-sitter Carve 0.2.1 grammar. Reinstall the parser with `:TSInstall carve` (#119).

**Full Changelog**: https://github.com/markup-carve/vim-carve/compare/0.2.0...0.2.1

## [0.2.0] - 2026-12-04

Classic Vim highlighting, the Neovim parser and `:CarveImport` follow Carve 0.2.

### Breaking

- The Neovim parser is tree-sitter-carve's Carve 0.2 grammar, loaded from the repository root under the `carve` language; run `:TSInstall carve` again and restart. The bundled queries are copied from that grammar (#96, #97, #98, #100, #101).
- `:CarveImport` runs `carve import --from FORMAT FILE`, the Carve 0.2 command; the 0.1 `carve migrate` is gone, so import needs a 0.2 CLI (#96).
- Bare `_x_`, `~x~` and `=x=`, the `{~old~>new~}` substitution, the lone `+` continuation line, `---` and `___` breaks, spaced breaks, `~~~` fences, the GFM separator row and the glued `|=>` alignment are no longer highlighted: Carve 0.2 reads them as text or as an ordinary row (#96).

### Fixes

- `std::vec[0]` and names that end in `-` or `_` are no longer colored as inline extensions (#113).

### Improvements

- `=` headings are highlighted beside `#` headings (#96).
- A heading, quote, attribute line, definition or term directly under paragraph text is shown as text, and a `%%` comment line no longer ends a paragraph, as Carve 0.2 reads them (#96).
- A caption is highlighted only directly below its block (#96).
- A `{$name}: value` snippet definition and a `{{ $name }}` snippet use are highlighted. A snippet use alone on its line ends the block above it (#110, #111).
- The Neovim highlights query paints table continuation rows, native header cells and span cells (#95).
- Leaf extension lines (`::youtube[ID]{width=640}`) and glued div names (`:::note`) are highlighted in Vim and Neovim. The Neovim parser moves to a newer grammar revision, so run `:TSInstall carve` again (#113).

## [0.1.9] - 2026-11-12

Classic Vim and the Neovim parser follow the Carve 0.1.14 readings.

### Fixes

- Progress `[/]` and blocked `[!]` task states are highlighted, and a continuation `+` after such an item is recognized (#88).
- A native `|=` header marker takes the header color instead of opening a highlight span across the cell (#88).
- A spaced thematic break ends a paragraph and is not read as a list marker (#89).

### Improvements

- Classic Vim follows the Carve 0.1.14 readings: braced cell alignment (`|={>}`), spaced thematic breaks, frontmatter without a closer runs to the end of the buffer, two spaces after a letter or roman dot marker, `(c)`, `(r)`, `->`, `<-` and `<->` stay text, and mention and tag names need an ASCII letter (#89).
- `:TSInstall carve` builds tree-sitter-carve main `24073c0`, which carries the Carve 0.1.14 readings (#88, #89, #94).
- The guide documents the carve-lsp export actions in Neovim, including Export as PDF (#91).

**Full Changelog**: https://github.com/markup-carve/vim-carve/compare/0.1.8...0.1.9

## [0.1.8] - 2026-10-23

### Fixed

- A lone `+` is highlighted as a continuation marker only where it attaches
  the next block, at the owning item's column; a refused `+` stays text, and
  glued quote prefixes `>+`, `>>+`, `> >+` and `>> +` are text (#80).
- A quoted item's `+` is highlighted two and three quotes deep and after
  blank quote lines (#81).
- A quote's first-block `+` followed by an indented quote line, and an
  indented `> +` on the first line, stay text (#84).
- Classic Vim highlights the `+` of an indented container: a quote, quoted
  quote or description opened in an item, an item opened after another
  marker (`- - x`), a tab-indented item, and a first-block `- > +` whose
  follower sits at column 0, the line's indent or the quote's column. A
  description's `: +` above a column-0 list is a marker (#85). Classic
  Vim does more work per line to place the marker, so very large files
  highlight somewhat slower.
- A checkbox is a task marker only when content follows it (#77).
- Classic Vim emphasis highlighting is faster on dense text (#71, #78).
- Neovim injects the language of a `{table}` csv or tsv fence (#75).
- The Neovim parser pin moves to tree-sitter-carve 0.1.11 (`4f400d1`), which
  reads a `+` glued to a quote prefix as text, attaches the block after a
  first-block `+` in footnotes and descriptions, and reads a quoted item's
  `+` at its content column as a marker (#82, #86).
- Neovim colors `table` as reserved above a CSV or TSV code include, from the
  re-copied tree-sitter-carve 0.1.11 queries (#86).

### Added

- `csv` and `tsv` fence bodies are highlighted: separators link to
  `Operator`, quoted fields to `String`, unquoted fields to `Identifier`
  (#72, #73, #74).
- The `+` continuation marker has its own highlight in classic Vim and is
  captured as an operator in the Neovim query (#76).

## [0.1.7] - 2026-10-14

### Fixed

- Frontmatter without a closing `---` no longer colors the rest of the
  buffer; the opening dashes are a thematic break (#70).
- Bare emphasis needs a word boundary outside its delimiters, so
  `snake_case_name`, `a/b/c`, `2*3*4`, `key=value=x`, `==x==` and URL paths
  stay plain. Emphasis and single-backtick code spans may cross one line
  break (#70).
- A list marker or `^ ` line after a paragraph stays prose, and a caption is
  colored only below a block that takes one, not after a heading, a
  paragraph or at the start of the document. A marker after a lazy
  continuation line still opens the next item (#70).
- Inside `> ` quotes, headings, list markers, definition terms, tables and
  container fences are recognized, and a quoted fence body stays code until
  its closer or the end of the quote. Indented headings and definitions
  inside list items are recognized (#70).
- `-->`, `<--`, `==>`, `<==`, `<=>` and the other engine arrows are
  typography; `=>` and upper-case `(C)`, `(R)`, `(TM)` are not (#70).
- `%%` opens a comment only at the start of a line or after a space, so
  `50%% off` and a tab before `%%` stay text (#70).
- `[ref]: url` and `[^id]: text` definition lines are no longer colored as
  links. A `|` line without a closing pipe is not a table row (#70).
- Section folding skips `#` lines inside code and comment blocks and
  `#######` lines; the list indent knows the `. item`, `a. item`, `iv) item`
  and `-{.c} item` markers and no longer treats `+ x` as a bullet (#70).
- `:TSInstall carve` builds the tree-sitter-carve 0.1.9 tag instead of 0.1.6,
  which misses the parser hang fix and the near-linear inline scan. The bundled
  queries are re-copied to match, so they compile against the installed grammar
  (#69).
- Quote text uses the normal text color by default instead of the comment color (#61).
- A `^ text` line before the first block remains prose, including after
  leading blank lines (#66, #67).

### Added

- PHP fences are highlighted by default. A body without a `<?php` opener is
  read as PHP, not as the HTML that Vim's own `php.vim` assumes at its top
  level (#63).

## [0.1.6] - 2026-10-08

### Fixed

- The bundled `sample.crv` matches its cross-reference against the id's own
  case. `</#plan>` was written as though it reached a heading `{#Plan}`; names
  compare case exactly from carve 0.1.8, so it did not, and the plugin no
  longer presents it as though it did (#58).
