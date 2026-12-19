" Vim syntax file
" Language:    Carve markup language
" Maintainer:  markup-carve/vim-carve
" Filenames:   *.crv
"
" Regex-based highlighting that works in classic Vim and in Neovim without
" tree-sitter. Constructs are grounded in the Carve cheat sheet. Highlight
" links target standard groups so any colorscheme renders sensible colors.

if exists('b:current_syntax')
  finish
endif

let s:save_cpo = &cpo
set cpo&vim

syntax sync minlines=50
" A lone `+` reads the line below it, so an edit there redraws it too.
syntax sync linebreaks=1
syntax spell toplevel

" ---------------------------------------------------------------------------
" Comments: %% line, text %% trailing, and %%% ... %%% fenced block.
" ---------------------------------------------------------------------------
" A `%%` opens a comment at the start of a line (after any indentation) or
" after a SPACE. Glued (`50%% off`) or after a tab it is literal text.
syntax match carveComment /\%(^[ \t]*\| \)\zs%%.*$/ contains=carveTodo,@Spell
syntax match carveTrailingComment / \zs%%.*$/ contained contains=carveTodo,@Spell
" A %%% fence line is a delimiter plus an insignificant tail (spec PART 9 S28):
" only the leading run of % is structural, so `%%% TODO` opens and `%%% end`
" closes, and `%%% html` is a comment rather than a raw block. \z( \) captures
" the opener width so \z1 closes on the SAME width, letting %%%% nest %%%.
syntax region carveCommentBlock matchgroup=carveCommentFence
      \ start=/^\s*\z(%\{3,}\).*$/ end=/^\s*\z1%\@!.*$/ contains=carveTodo,@Spell
syntax keyword carveTodo contained TODO FIXME XXX NOTE

" ---------------------------------------------------------------------------
" Line shapes shared by the paragraph and list item contexts below.
" ---------------------------------------------------------------------------
" A list marker, with an optional glued attribute block (`-{.c} item`).
" A letter or roman marker with a dot needs two spaces (carve#4828).
let s:marker = '\%(\%([-*]\|\d\+[.)]\|\%(\a\|[ivxlcdmIVXLCDM]\+\))\|\.\)\%({[^}]*}\)\=\|\%(\a\|[ivxlcdmIVXLCDM]\+\)\.\%({[^}]*}\)\=\%(  \)\@=\)'
let s:marker_line = '[ \t]*' . s:marker . ' \+\S'
" A list item region per marker column (`carveListItemN`, see below).
let s:item_cols = range(0, 32)
let s:item_names = join(map(copy(s:item_cols), '"carveListItem" . v:val'), ',')
execute 'syntax cluster carveListItems contains=' . s:item_names
" Lines that end a paragraph. In Carve 0.2 only a code fence, a `:::` fence, a
" `%%%` comment fence, a table row and a `***` break interrupt (U-001 to
" U-013). `i` is the indentation allowed before the opener.
function! s:interrupt(i) abort
  return '\%(' . a:i . '`\{3,}\%([^`]*`\)\@!'
        \ . '\|' . a:i . ':\{3,}'
        \ . '\|' . a:i . '|.*|\s*$'
        \ . '\|' . a:i . '%\{3,}'
        \ . '\|' . a:i . '\*\{3,}\s*$'
        \ . '\)'
endfunction
" Block openers that do not interrupt a paragraph: under text they are lazy
" text, elsewhere they open their block (U-001 to U-010).
function! s:opener(i) abort
  return '\%(' . a:i . '>\%( \|$\)'
        \ . '\|' . a:i . ':: \+\S'
        \ . '\|' . a:i . '%%'
        \ . '\|' . a:i . '{[^}]*}\s*$'
        \ . '\|' . a:i . '\*\=\[\^\=[^]]\+\]: '
        \ . '\|\%(#\{1,6}\|=\{1,6}\) \+\S'
        \ . '\)'
endfunction

" ---------------------------------------------------------------------------
" Headings: = .. ====== or # .. ###### (C2-B-151, C2-B-152)
" ---------------------------------------------------------------------------
syntax match carveHeading1 /^\%(#\|=\) \+\S\@=.*$/      contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveHeading2 /^\%(##\|==\) \+\S\@=.*$/     contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveHeading3 /^\%(###\|===\) \+\S\@=.*$/    contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveHeading4 /^\%(####\|====\) \+\S\@=.*$/   contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveHeading5 /^\%(#####\|=====\) \+\S\@=.*$/  contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveHeading6 /^\%(######\|======\) \+\S\@=.*$/ contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell

" ---------------------------------------------------------------------------
" Block attributes: {#id .class key=value} on their own line.
" ---------------------------------------------------------------------------
syntax match carveBlockAttr /^\s*{[^}]*}\s*$/
      \ contains=carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang
syntax match carveAttrId    /#[[:alnum:]_-]\+/ contained
syntax match carveAttrClass /\.[[:alnum:]_-]\+/ contained
syntax match carveAttrKey   /[[:alnum:]_-]\+=/  contained
" The language attribute (markup-carve/carve#1114): a colon, then an optional
" tag of 1-8 alphanumeric subtags joined by hyphens.
"
" Both guards are load-bearing. The lookbehind keeps it an ITEM: an unquoted
" value may itself begin with a colon (`{key=:fr}`) at the offset the value
" starts at. The lookahead is what makes an over-long tag prose rather than a
" partial match - without it `{:toolongtag}` colours `:toolongt` as a language.
syntax match carveAttrLang  /\%({\|\s\)\@<=:\%([[:alnum:]]\{1,8}\%(-[[:alnum:]]\{1,8}\)*\)\=\%([ \t}]\)\@=/ contained

" ---------------------------------------------------------------------------
" Blockquotes and captions / attributions.
" ---------------------------------------------------------------------------
" A `>` marker takes a SPACE, or stands alone on its line. Not any `\s`:
" verified against carve-rs, `>no space`, `>>x`, `>> x` and `>\tx` are all
" paragraphs - nesting is written `> > x`, a space per marker, and a tab does
" not separate (markup-carve/carve#525).
syntax match carveBlockquote /^[ \t]*>\( \|$\).*$/ contains=@carveQuoted,@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
      \ nextgroup=carveCaption skipnl
" A caption belongs to the block above it: a table, a code block, a quote, an
" image or display math line, a figure group. It is reachable only through
" those blocks' nextgroup, so a `^ ` line after a paragraph, a heading, a list
" item or at the start of the document stays prose.
syntax match carveCaption    /^[ \t]*\^ \+\S\@=.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell

" Blocks inside a quote, after its `> ` markers.
let s:quoted = '\%(^\%([ \t]*>\%( \|$\)\)\+[ \t]*\)\@<='
execute 'syntax match carveQuotedHeading /' . s:quoted . '\%(#\{1,6}\|=\{1,6}\) \+\S.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell'
execute 'syntax match carveQuotedListMarker /' . s:quoted . s:marker . '\ze \+\S/ contained'
execute 'syntax match carveQuotedDefTerm /' . s:quoted . ':: \+\S.*$/ contained contains=@carveInline,@Spell'
execute 'syntax match carveQuotedTable /' . s:quoted . '|.*|\s*$/ contained contains=carveTableSep,carveTableHeader,carveTableCellAttr,@carveInline,@Spell'
execute 'syntax match carveQuotedDivFence /' . s:quoted . ':\{3,}.*$/ contained contains=carveAdmonition,carveDivTitle,carveDivLabel'
syntax cluster carveQuoted contains=carveQuotedHeading,carveQuotedListMarker,carveQuotedDefTerm,carveQuotedTable,carveQuotedDivFence

" ---------------------------------------------------------------------------
" Lists: -, *, +, ordered (1. 1) a. A. i. I. ...), task markers.
"
" MARKER REQUIRES CONTENT (markup-carve/carve#513): a marker followed by
" whitespace only is prose - carve-rs renders `-<space>` as `<p>-</p>`. Vim's
" `\s` is space-and-tab only and never the newline, so a BARE marker already
" failed to match; the trailing-whitespace forms are what needed the guard.
" `\S\@=` is a lookahead, so the highlighted extent is unchanged. Vim's `\S`
" also counts NBSP as non-space, which is what Carve wants.
" The BARE DOT is a marker on its own (carve#472): `.` continues an ordered
" sequence, and is the only marker allowed to drop its VALUE - the number. It
" still needs content: carve-rs renders `. ` as `<p>.</p>`, the same as every
" other content-less marker, so the guard above applies to it too.
" ---------------------------------------------------------------------------
" `+` IS NOT A BULLET (PART 9 SS17): `+ x` and `+ [ ] x` both render as
" paragraphs. Including it here painted a list marker on two shapes the engine
" calls prose, and stole the table continuation row's marker - the one `+` line
" that does open something (markup-carve/vim-carve#31).
syntax match carveListBullet /^\s*[-*]\%({[^}]*}\)\= \+\S\@=/me=e-1 contains=carveInlineAttr
syntax match carveListNumber /^\s*\%(\%(\d\+[.)]\|\%(\a\|[ivxlcdmIVXLCDM]\+\))\|\.\)\%({[^}]*}\)\= \+\|\%(\a\|[ivxlcdmIVXLCDM]\+\)\.\%({[^}]*}\)\=  \+\)\S\@=/me=e-1 contains=carveInlineAttr
syntax match carveListTask   /^\s*[-*] \+\[[ xX\-_\/!>?]\]\ze \+[ \t]*\S/
      \ contains=carveListBullet,carveTaskMark
syntax match carveTaskMark   /\[[ xX\-_\/!>?]\]/ contained

" Definition lists: '::' term then ':' definition.
syntax match carveDefTerm /^:: \+\S\@=.*$/ contains=@carveInline,@Spell
" A `:` line is a description only below a term; a lazy or a lone one is
" paragraph text (markup-carve/carve#3493).
" The list runs from its term over descriptions, blank and indented lines.
syntax region carveDefList start=/^\ze:: \+\S/ end=/^\ze\%(::\= \)\@!\S/
      \ transparent contains=TOP
syntax match carveDefBody /^:\s\+\S\@=.*$/ contained containedin=carveDefList contains=@carveInline,@Spell

" A lone `+` line is text in Carve 0.2 (U-014 to U-017): there is no
" continuation marker to color.

" ---------------------------------------------------------------------------
" Math spans: inline $`..` and display $$`..`  (the ```math BLOCK is
" defined with the other fenced blocks, at the end of this file).
" ---------------------------------------------------------------------------
syntax region carveMathInline matchgroup=carveMathDelim
      \ start=/\$`/ end=/`/ keepend oneline contains=@NoSpell
syntax region carveMathDisplay matchgroup=carveMathDelim
      \ start=/\$\$`/ end=/`/ keepend contains=@NoSpell

" Inline literal: !`...` -- a `!` prefix on a verbatim span, mirroring the
" $`...` math prefix. Renders as literal prose (no <code>). The `!` start is
" leftmost, so it wins over carveCode (which starts at the backtick); carveImage
" (!\[) is unaffected since the literal requires a backtick after the `!`.
syntax region carveLiteralInline matchgroup=carveLiteralDelim
      \ start=/!`/ end=/`/ oneline keepend contains=@NoSpell

" A run of glued valid attribute blocks (C2-I-028 to C2-I-034) and the opener
" heads it may end (`code_fence_opener` and `div_opener` in the spec's
" data/line-shapes.json). A bare key never starts with `_` (C2-I-031), so
" `{_x}` is a braced underline, not a block.
let s:attr_value = '\%("\%([^"\\]\|\\.\)*"\|''\%([^''\\]\|\\.\)*''\|[^ \t"''\\|}]\+\)'
let s:attr_part = '\%(#[[:alnum:]_-]\+\|\.[[:alnum:]_-]\+'
      \ . '\|:\%([[:alnum:]]\+\%(-[[:alnum:]]\+\)*\)\='
      \ . '\|[[:alpha:]][[:alnum:]_-]*\%(=' . s:attr_value . '\)\='
      \ . '\|_[[:alnum:]_-]*=' . s:attr_value . '\)'
let s:attr_run = '\%({ *' . s:attr_part . '\%( \+' . s:attr_part . '\)* *}\)\+'
let s:title = '"\%([^"\\]\|\\.\)*"'
let s:label = '\[[^]]*\]'
let s:tail = '\%( \+' . s:title . '\)\=\%( \+' . s:label . '\)\= *'
let s:code_head = '^\s*`\{3,}\%([^`]*`\)\@! \=\%([#+./[:alnum:]_-]\+' . s:tail
      \ . '\|' . s:title . '\%( \+' . s:label . '\)\= *\|' . s:label . ' *\)\='
let s:div_head = '^\s*:\{3,}\%( *[[:alnum:]_-]\+' . s:tail
      \ . '\| \+' . s:title . '\%( \+' . s:label . '\)\= *\| \+' . s:label . ' *\| \+\)'

" ---------------------------------------------------------------------------
" Divs / admonitions: ::: type "title" [label] ... :::
" ---------------------------------------------------------------------------
syntax match carveDivFence /^\s*:\{3,}.*$/
      \ contains=carveAdmonition,carveDivTitle,carveDivLabel,carveOpenerAttr
syntax keyword carveAdmonition contained note tip warning danger info success example quote
syntax match carveDivTitle /"\%([^"\\]\|\\.\)*"/ contained
syntax match carveDivLabel /\[[^]]*\]/ contained

" A LINE BLOCK (`::: |`) and a LOCAL HARD-BREAK BLOCK (`::: \`), spec PART 9
" S23. Both are colon fences whose kind is a single punctuation mark rather
" than a word, so `carveDivFence` above already coloured the line -- as a
" generic container, which is the one thing they are not: inside them every
" intra-stanza newline is a hard break.
"
" The OPENER is what carries the distinction, so the opener is what gets a
" name; the body is ordinary inline content and the closer is an ordinary
" `:::`, which carveDivFence claims exactly as it does for every other
" container. This is the shape carve-grammars' Sublime and tree-sitter
" surfaces use for the same two constructs.
"
" Defined AFTER carveDivFence on purpose: both patterns start at the same
" column, and Vim gives the later definition priority.
syntax match carveLineBlock      /^\s*:\{3,} \+|\s*$/
syntax match carveLocalHardBreak /^\s*:\{3,} \+\\\s*$/

" The FENCED BLOCK QUOTE (`::: >`) is the third member of that family
" (markup-carve/carve#1718). It builds the block quote the marker-prefixed
" form builds, written without a marker on every line, so it links to the
" quote group rather than to Type: the sigil is the only thing on the line
" saying which container opened.
syntax match carveFencedQuote    /^\s*:\{3,} \+>\s*$/

" A BARE `::: figure` opener - the fence, its separator, the kind word, and
" NOTHING else - is a composite figure (PART 9 4c, markup-carve/carve#1215): one
" figure of ordered panels, not an admonition. `\s*$` is the whole distinction,
" after an optional run of opener attributes (C2-B-255: `::: figure {#f}`);
" `::: figure "T"` and `::: figure [g]` match nothing here and stay the generic
" container the clause says they stay. A glued name opens the same div
" (C2-B-119), so `:::figure` is a group too.
"
" A REGION rather than a match, and the region is what carries the rule that
" GROUPS DO NOT NEST. Its `contains` omits carveFigureGroup, so a bare
" `::: figure` anywhere inside an open group - at any depth, through a quote or
" a list item as readily as directly - falls through to carveDivFence, which is
" the generic reading the clause degrades it to. A plain `syntax match` cannot
" say that: it has no notion of being inside anything, and it coloured every
" nested opener as another group.
"
" `\z(` / `\z1` is the colon-fence depth rule (PART 9 12): the region closes on
" a fence of the SAME length as the one that opened it, which is what lets
" `::::` nest inside `:::`. `keepend` stops an inner item from carrying the
" region past its own closer.
"
" The separator is a SPACE run, never a tab (grammar PART 7, MARKER SEPARATORS):
" `:::` + TAB + `figure` opens nothing, so it is left to carveDivFence, which
" over-colours it exactly as it does today.
"
" The group caption needs no rule: it is an ordinary `^ ` line below the closing
" fence, and the region ends AT that fence, so carveCaption claims it at the top
" level exactly as it claims every other caption.
"
" `TOP`, not `ALLBUT`: `ALLBUT` admits every contained group, so prose in a
" group took the code-language group and the fenced languages, tables and
" quotes inside it lost their own rules.
execute 'syntax region carveFigureGroup'
      \ . ' matchgroup=carveFigureGroupFence'
      \ . ' start=/^\s*\z(:\{3,}\) *figure\ze\%( *' . s:attr_run . '\)\=\s*$/'
      \ . ' end=/^\s*\z1\s*$/'
      \ . ' keepend'
      \ . ' contains=TOP,carveFigureGroup,carveParagraph,carveSnippetDef,@carveListItems'
      \ . ' nextgroup=carveCaption skipnl'

" ---------------------------------------------------------------------------
" Tables: | cell | with |= headers, alignment and span markers.
" ---------------------------------------------------------------------------
" A row ends in a pipe; `| a | b` without one is prose.
syntax match carveTable /^\s*|.*|\s*$/ contains=carveTableSep,carveTableHeader,carveTableCellAttr,@carveInline,@Spell
      \ nextgroup=carveCaption skipnl
syntax match carveTableSep    /[|]/ contained
" The header marker is defined after the pipe so it wins at the same column.
syntax match carveTableHeader /|=/ contained
" The cell's attribute block is glued to `|` or `|=`; alignment is its first
" token (`|={>} a |`, `|{< .x} b |`). A glued `|=<` is cell text (U-056).
syntax match carveTableCellAttr /\%(|=\=\)\@<={[^}]*}/ contained
" A GFM separator row is an ordinary row in Carve 0.2 (U-055).

" A TABLE CONTINUATION ROW: `+` then cells, ending in a pipe
" (`continuation_row = '+', table_cell, {'|', table_cell}, '|', newline`).
" It merges into the cell above it, so it is a table row and not a list item -
" which is what the bullet rule used to make of it. Defined after carveTable so
" the two never race, and it carries the same contained groups so its cells and
" pipes highlight the way every other row's do.
syntax match carveTableContinuation /^\s*+.*|\s*$/
      \ contains=carveTableSep,carveTableHeader,carveTableCellAttr,@carveInline,@Spell
      \ nextgroup=carveCaption skipnl

" ---------------------------------------------------------------------------
" Reference & footnote definitions at start of line.
"   [ref]: url   /   [^id]: footnote   /   *[ABBR]: expansion
" ---------------------------------------------------------------------------
" The definition rules themselves come after the inline rules (see below),
" so a link rule starting at the same `[` does not claim the line.
syntax match carveRefLabel  /\[[^]]*\]/ contained
syntax match carveAbbrLabel /\*\[[^]]*\]/ contained

" ===========================================================================
" Inline constructs (cluster @carveInline).
" ===========================================================================

" Escapes: backslash + ASCII punctuation, and hard line break (\ at EOL).
syntax match carveEscape /\\[!-/:-@[-`{-~]/
syntax match carveHardBreak /\\$/

" A bare delimiter never pairs across a link destination or an autolink
" (PART 9 S9 E2a). Vim patterns cannot recurse, so parentheses nest two deep
" in a destination and brackets two deep in a label. The rules built from these
" pieces are delimited by a backtick, which none of them contains.
let s:dest_char = '\\[()\\]\|[^ \t()]'
let s:dest_nest = '\%(' . s:dest_char . '\|(\%(' . s:dest_char . '\)*)\)'
let s:link_dest = '\%(' . s:dest_char . '\|(' . s:dest_nest . '*)\)*'
let s:link_title = '\%( \%("\%(\\"\|[^"]\)*"\|''\%(\\''\|[^'']\)*''\)\)\='
let s:label_char = '\\.\|[^]\\[]'
let s:link_label = '\[\%(' . s:label_char . '\|\[\%(' . s:label_char . '\)*\]\)*\]'
let s:url_autolink = '<\a[[:alnum:]+.-]*:\%([[:alnum:]._~:/?#[\]@!$&''()*+,;=%-]'
      \ . '\|[^\x01-\u009f\u00a0\u00ad\u0600-\u0605\u061c\u06dd\u070f\u0890\u0891\u08e2'
      \ . '\u1680\u180e\u2000-\u200f\u2028-\u202f\u205f-\u2064\u2066-\u206f\u3000\ufeff'
      \ . '\ufff9-\ufffb\U000110bd\U000110cd\U00013430-\U0001343f\U0001bca0-\U0001bca3'
      \ . '\U0001d173-\U0001d17a\U000e0001\U000e0020-\U000e007f]\)\+>'
let s:email_autolink = '<[[:alnum:]._+-]\+@\%([[:alnum:]_-]\+\.\)\+\a\+>'
let s:opaque = '\%(!\=' . s:link_label . '(' . s:link_dest . s:link_title . ')'
      \ . '\|' . s:url_autolink . '\|' . s:email_autolink . '\)'

" Emphasis. Carve: /italic/ *bold* _underline_ ~strike~ =highlight=
" (bare ^..^ / ,..., are NOT sup/sub -- only braced {^..^} / {,..,} are).
"
" Flanking: an opener follows neither a word character nor its own delimiter
" and precedes a non-space that is not the delimiter again; a closer follows a
" non-space and precedes no letter or digit. So `snake_case_name`, `a/b/c`,
" `2*3*4`, `key=value=x`, `==x==` and the slashes of a URL stay literal.
" `=` also never opens before `>`, the tail of the `=>` and `==>` arrows.
"
" A run may cross ONE line break: the start looks ahead for a closer on its
" own line or the next, so an opener with no closer opens nothing.
let s:wordch = '[[:alnum:]\u00aa\u00b5\u00ba\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u02ff\u0370-\u03ff\u0400-\u052f\u0590-\u06ff\u0900-\u0dff\u0e00-\u0eff\u1100-\u11ff\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]'
function! s:emphasis(group, delim, extra_open, contains) abort
  let l:d = a:delim
  " `\%#=2` keeps these on the NFA engine: the backtracking fallback Vim uses on a
  " long line rejects the wide ranges in s:wordch (E945).
  " The first lookahead rejects unclosed openers. Its ASCII guard is a subset
  " of s:wordch, so the second lookahead still decides Unicode boundaries.
  " Scan plain text in runs and test links only at their sigils. Keep each
  " atom committed so a delimiter in a destination cannot be retried as text.
  let l:plain = '[^!<\[\n' . substitute(l:d, '\\', '', 'g') . ']\+'
  let l:atom = '\%(' . l:plain . '\|' . s:opaque . '\|[!<\[]\|' . l:d . '\)\@>'
  let l:open = '\%#=2\%(\w\|' . l:d . '\)\@1<!' . l:d . '\%(\s\|' . l:d . a:extra_open . '\)\@!'
        \ . '\%(\%([^\n]*\n\)\=[^\n]\{-}\S' . l:d . '[A-Za-z0-9]\@!\)\@='
        \ . '\%(\%([^\n]*\n\)\=\%(' . l:atom . '\)\{-}\S\@1<=' . l:d . s:wordch . '\@!\)\@='
  let l:close = '\%#=2\S\@1<=' . l:d . s:wordch . '\@!'
  execute 'syntax region ' . a:group . ' matchgroup=carveDelim start=`' . l:open . '` end=`' . l:close . '`'
        \ . ' skip=`' . s:opaque . '` keepend contains=' . a:contains . ' concealends'
endfunction
call s:emphasis('carveItalic', '/', '', 'carveEscape')
call s:emphasis('carveBold', '\*', '', 'carveEscape,carveItalic')
" Bare `_x_`, `~x~` and `=x=` are text in Carve 0.2 (U-065 to U-067); only the
" braced forms below mark underline, strike and highlight.

" Bold italic, the combined `/*text*/` opener (grammar `bold_italic`). The
" boundary guards apply to the OUTER `/`; the inner `*` is part of the
" two-character token, not separately guarded. Without a rule of its own the
" carveItalic region above claimed the whole run, so a bold-italic span looked
" merely italic. Defined after carveItalic so it wins the tie at the `/`.
execute 'syntax match carveBoldItalic `/\*\s\@!\%(\%(' . s:opaque . '\|[^*]\)\@>\)\+\*/` contains=carveEscape'

" Superscript / subscript: braced forms only, {^text^} and {,text,}.
syntax match carveSuper /{\^[^{}]*\^}/ contains=carveEscape
syntax match carveSub   /{,[^{}]*,}/   contains=carveEscape

" FORCED (braced) emphasis: {/x/} {*x*} {_x_} {~x~} {=x=}. The braced spelling
" is what lets a delimiter work intraword, and the spec counts each as its own
" construct.
"
" One rule per delimiter, where there used to be one `carveBraceInline` for all
" five. That rule read `{[/*_~=][^{}]*[/*_~=]}`, which accepted a MISMATCHED
" pair: `{/x*}` closes nothing in Carve and is literal text, and it was
" coloured as emphasis. It also gave all five the same `Special` colour, so
" `{*x*}` did not look bold the way `*x*` does. Splitting fixes both, and each
" rule links to the same group as its bare twin below.
"
" `{~old~>new~}` is a forced strike of `old~>new` in Carve 0.2 (U-069).
syntax match carveForcedItalic    ,{/[^{}]\+/}, contains=carveEscape
syntax match carveForcedBold      /{\*[^{}]\+\*}/ contains=carveEscape
syntax match carveForcedUnderline /{_[^{}]\+_}/   contains=carveEscape
syntax match carveForcedStrike    /{\~[^{}]\+\~}/ contains=carveEscape
syntax match carveForcedHighlight /{=[^{}]\+=}/   contains=carveEscape

" Inline code (verbatim) and raw inline `code`{=html}.
syntax region carveCode matchgroup=carveDelim start=/`/ end=/`/ oneline keepend contains=@NoSpell
" A single-backtick span whose closer is on the next line.
syntax region carveCode matchgroup=carveDelim start=/`\%([^`\n]*\n[^`\n]*`\)\@=/ end=/`/ keepend contains=@NoSpell
syntax match carveRawInline /`[^`]*`{=[[:alnum:]_+-]\+}/ contains=@NoSpell

" Links, autolinks, images, cross-refs, references.
syntax region carveLink matchgroup=carveDelim start=/\[/ end=/\]/ oneline keepend
      \ nextgroup=carveLinkUrl,carveLinkRef contains=@carveInlineNoLink concealends
execute 'syntax match carveLinkUrl `(' . s:link_dest . s:link_title . ')` contained contains=carveUrl'
syntax match carveLinkRef /\[[^]]*\]/ contained
execute 'syntax match carveImage `!\[[^]]*\](' . s:link_dest . s:link_title . ')` contains=carveUrl'
" An image has the same three forms as a link, and only the leading `!` and the
" rendered element differ. Without these two rules the `!` was left as prose and
" the rest was claimed by carveLink, so `![alt][ref]` was coloured as a
" reference LINK - the surface said something false about the document.
" The full form takes a non-empty label; the collapsed one takes `[]` and reuses
" the definition the label would have named.
syntax match carveReferenceImage /!\[[^]]*\]\[[^]]\+\]/
syntax match carveCollapsedImage /!\[[^]]*\]\[\]/
execute 'syntax match carveAutolink `' . s:url_autolink . '\|' . s:email_autolink . '` contains=carveUrl'
syntax match carveCrossRef /<\/#[[:alnum:]_-]\+>/
syntax match carveUrl /\%(https\?\|ftp\|mailto\):[^ \t)>]\+/ contained

" Footnote references and inline footnotes.
syntax match carveFootRef /\[\^[^]]\+\]/
syntax match carveFootInline /\^\[[^]]*\]/ contains=@carveInlineNoLink

" Spans: [text]{.class}
syntax match carveSpan /\[[^]]*\]{[^}]*}/ contains=carveAttrClass,carveAttrId,carveAttrKey,carveAttrLang

" Inline attributes attached to a preceding element: {#id .class k=v}
" The language branch is spelled out rather than folded into the leading `[#.]`
" class, because the tag has a LENGTH limit: a subtag is at most eight
" characters, so `{:toolongtag}` is prose and not an attribute block at all.
syntax match carveInlineAttr /{\%([#.][^}]*\|:\%([[:alnum:]]\{1,8}\%(-[[:alnum:]]\{1,8}\)*\)\=\%([ \t][^}]*\)\=\)}/
      \ contains=carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang

" Extension inline: :type[content]{attrs}. The name ends in a letter or digit,
" and no extension starts behind a letter, a digit or an unescaped colon, so
" `config:items[0]`, `std::vec[0]` and `:a-[x]` are text (C2-I-094, C2-I-129).
let s:ext_name = '\%([[:alpha:]]\|[[:alpha:]_][[:alnum:]_-]*[[:alnum:]]\)'
execute 'syntax match carveExtInline /\%([[:alnum:]]\|\%(^\|[^\\]\):\)\@<!:' . s:ext_name . '\[[^]]*\]/'

" Citations: [@key, loc; -@key2] and [+@key] -- no (url)/[ref]/{attr} tail.
" Highlights the entire bracket as a citation, with the @key sub-match.
" Key charset: [A-Za-z0-9_][A-Za-z0-9_:.#$%&+?<>~/-]*
syntax match carveCitationKey /@[[:alnum:]_][[:alnum:]_:.#$%&+?<>~\/-]*/ contained
syntax region carveCitation matchgroup=carveCitationDelim
      \ start=/\[+\?[^]]*@[[:alnum:]_]/ end=/\]\%([([\{]\)\@!/
      \ oneline keepend contains=carveCitationKey

" CodeCallout markers: <N> where N is one or more digits.
" Appears trailing in fenced-code lines and leading in callout list items.
syntax match carveCallout /<\d\+>/

" Mentions and tags.
" A name holds an ASCII letter: `#123` and `@5` are text (carve#4809).
syntax match carveMention /\%(^\|\s\)\zs@\%([[:alnum:]_-]*\a\)\@=[[:alnum:]_][[:alnum:]_-]*/
syntax match carveTag     /\%(^\|\s\)\zs#\%([[:alnum:]_-]*\a\)\@=[[:alnum:]_][[:alnum:]_-]*/

" RESERVED INCLUDE DIRECTIVE, `{{ path #section @opt:value }}` (spec PART 9
" S19, markup-carve/carve#291). The core leaves it literal, but a highlighter
" that does not know the shape shreds it into the constructs its own selector
" is spelled with: `#intro` IS tag syntax and `@key:value` IS mention syntax,
" so the two rules above claimed pieces of a directive they have nothing to do
" with. Defined AFTER them so it wins the tie, and `contains=` admits only the
" directive's own parts - that exclusion, not the color, is the fix.
"
" Both pads are required (`{{path}}` is ordinary text, grammar PART 6) and
" `oneline` because the directive is one token upstream and cannot cross a line
" break; an unterminated `{{` therefore never opens a region and stays prose.
syntax match carveIncludeSection /#[[:alpha:]_][[:alnum:]_-]*/ contained
syntax match carveIncludeOptionName /@[[:alpha:]_][[:alnum:]_-]*/ contained
" An option VALUE is an `attribute_value`, so it may be quoted and then carries
" spaces; read as a run of non-space characters it scoped `"two` and left
" `words"` out (markup-carve/vim-carve#35, upstream carve-grammars#411). An
" UNTERMINATED quote must fall back to the unquoted run and still stop at the
" space rather than pair with a quote further along, so both quoted
" alternatives require their closer. `\zs` anchors the value to the option's
" OWN colon: a lookbehind on the bare colon also started a second value at a
" colon inside a quoted one. Vim collections do not match a line break and the region
" is `oneline`, so the newline bound `quoted_value` needs [CARVE-P4-006] is
" already supplied here.
syntax match carveIncludeOptionValue
      \ /\%(@[[:alpha:]_][[:alnum:]_-]*:\)\@<=\%("\%(\\.\|[^"\\]\)*"\|'\%(\\.\|[^'\\]\)*'\|[^ \t}]\+\)/
      \ contained
syntax match carveIncludeOption
      \ /@[[:alpha:]_][[:alnum:]_-]*:\%("\%(\\.\|[^"\\]\)*"\|'\%(\\.\|[^'\\]\)*'\|[^ \t}]*\)/
      \ contained contains=carveIncludeOptionName,carveIncludeOptionValue
syntax match carveIncludePath /"[^"]*"\|[^#@}[:space:]"][^#@}[:space:]]*/ contained
" The closer is the first `}}` OUTSIDE a quoted run; a quoted run may contain
" the pair (markup-carve/carve#2013). `end` alone cannot express that - it fired
" at the first pair whatever the quoting, so BOTH halves closed early: a quoted
" PATH lost `@k` to carveMention and a quoted VALUE stopped mid-string. `skip`
" is the region-level form of the rule: the end search resumes AFTER a quoted
" run, so a pair inside one cannot close the region. An UNTERMINATED quote
" matches no skip (a Vim collection does not cross a line break), so the
" fallback to the first `}}` is preserved.
syntax region carveInclude matchgroup=carveIncludeDelim
      \ start=/{{[ \t]\@=/
      \ skip=/"\%(\\.\|[^"\\]\)*"\|'\%(\\.\|[^'\\]\)*'/
      \ end=/[ \t]\@<=}}/
      \ oneline keepend
      \ contains=carveIncludePath,carveIncludeSection,carveIncludeOption
" The parts are reachable ONLY through the region above, so they are all
" `contained`: a path pattern with no sigil of its own would otherwise claim
" `:::: figure` as a path.

" A snippet use `{{ $name }}` (C2-I-128, C2-B-237): space pads only, no option.
" Defined after carveInclude so it wins the tie at the same `{{`.
syntax match carveSnippetUse /{{ \+\$[A-Za-z0-9_][A-Za-z0-9_-]* \+}}/ contains=carveSnippetName
syntax match carveSnippetName /\$[A-Za-z0-9_][A-Za-z0-9_-]*/ contained

" Symbol shortcodes :name: (word boundary; first name char is a letter, digit,
" + or -, so :+1:/:-1: match but :_x: stays literal).
syntax match carveSymbol  /\%(^\|\s\|[([]\)\zs:[[:alnum:]+-][[:alnum:]_+-]*:/

" Smart typography. The arrow match owns its complete sign run (C2-I-115).
" A comparison is exact among < > = !, while adjacent hyphens are allowed
" (C2-I-117). The run boundaries keep a rejected long shaft as text.
syntax match carveTypography /\%([<>=!-]\)\@<!\%(<--->\|<-->\|<---\|<--\|--->\|-->\|<===>\|<==>\|<===\|<==\|===>\|==>\)\%([<>=!-]\)\@!/
syntax match carveTypography /\%([<>=!]\)\@<!\%(!=\|<=\|>=\)\%([<>=!]\)\@!/
syntax match carveTypography /{--}\|\.\.\.\|\%(+\)\@<!+-\%([+-]\)\@!\|(tm)/
" Hyphen runs are dashes only when they are not attached to an angle bracket.
syntax match carveTypography /\%(<\)\@<!\%(-\)\@<!-\{2,}\%([->]\)\@!/

" CriticMarkup: {+ins+} {-del-} {#comment#}
syntax region carveCriticIns matchgroup=carveCriticDelim start=/{+/ end=/+}/ oneline keepend
syntax region carveCriticDel matchgroup=carveCriticDelim start=/{-/ end=/-}/ oneline keepend
syntax region carveCriticCom matchgroup=carveCriticDelim start=/{#/ end=/#}/ oneline keepend

" A DELIMITED INLINE COMMENT, `{% ... %}` (spec PART 9 S21a,
" markup-carve/carve#1239). It hides its payload the way `%%` hides the rest of
" a line, so `contains=` admits only carveTodo: the emphasis and attribute
" rules must not reach inside, or `{% *not bold* %}` colours a bold run inside
" a comment. Defined after the inline rules so it wins a tie, and `oneline`
" because the payload cannot cross a line break. A `{%` inside a code span
" stays code: carveCode starts at the backtick, one column earlier.
syntax region carveCommentInline matchgroup=carveCommentDelim
      \ start=/{%/ end=/%}/ oneline keepend contains=carveTodo,@Spell

" OPENER ATTRIBUTES (C2-B-254): a code fence or div opener may end with a run
" of glued valid attribute blocks (C2-I-028 to C2-I-033). The lookbehind is the
" opener grammar of C2-B-117 and C2-B-119, so the run is only coloured where it
" applies: never behind a raw `=FORMAT` (C2-B-105) or a sigil (C2-B-122), and
" behind a bare div run only after a space (`:::{.x}` is text). Not contained:
" a `::: figure {#f}` group (C2-B-255) leaves the run to the top level, so it
" is defined after CriticMarkup and wins the tie at `{#f href=#}`.
execute 'syntax match carveOpenerAttr /\%(\%(' . s:code_head . '\)\|\%(' . s:div_head . '\)\)\@<='
      \ . s:attr_run . '\ze[ \t]*$/'
      \ . ' contains=carveOpenerAttrValue,carveAttrId,carveAttrClass,carveAttrKey,carveOpenerAttrLang'
" A value is opaque: `{href=/a#top}` holds no id.
" A language tag has no length limit here (C2-I-030).
syntax match carveOpenerAttrLang /\%({\| \)\@<=:\%([[:alnum:]]\+\%(-[[:alnum:]]\+\)*\)\=\%([ }]\)\@=/ contained
execute 'syntax match carveOpenerAttrValue /=\@<=' . s:attr_value . '/ contained'
unlet! s:attr_value s:attr_part s:attr_run s:title s:label s:tail s:code_head s:div_head

" Inline cluster (note: no link inside link to avoid recursion).
syntax cluster carveInlineNoLink contains=carveInclude,carveSnippetUse,carveItalic,carveBold,carveBoldItalic,carveSuper,carveSub,carveCode,carveLiteralInline,carveEscape,carveHardBreak,carveMention,carveTag,carveSymbol,carveTypography,carveForcedItalic,carveForcedBold,carveForcedUnderline,carveForcedStrike,carveForcedHighlight,carveAutolink,carveCrossRef,carveFootRef,carveMathInline,carveCitation,carveCallout
syntax cluster carveInline contains=@carveInlineNoLink,carveCommentInline,carveLink,carveImage,carveReferenceImage,carveCollapsedImage,carveSpan,carveFootInline,carveRawInline,carveExtInline,carveInlineAttr,carveCriticIns,carveCriticDel,carveCriticSub,carveCriticCom

" ---------------------------------------------------------------------------
" Paragraph and list item contexts.
"
" Only the 0.2 interrupters (or a blank line) end a paragraph, so a paragraph
" that starts in column 0 holds every other block opener as text: a heading,
" quote, list marker, attribute line, definition, term or caption. A line opening with an image or display
" math opens no paragraph, so a caption can still follow it.
"
" A list item runs over its lazy continuation lines and its indented content,
" up to the next marker line, a block opener in column 0, or a blank line
" followed by an unindented line. It does not hold a paragraph region, so a
" marker inside it opens the next (or a nested) item.
" ---------------------------------------------------------------------------
" A snippet definition `{$name}: value` (C2-B-236) at column 0, like a use
" alone on its line (C2-B-237), is a one-line block; a marker with an id
" defines nothing. As a lazy line of an open
" paragraph it is text: the paragraph region does not hold this group.
let s:snip_parts = '\%([^{}#"'']\|"\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*''\)*'
let s:snippet_def = '{\$[A-Za-z0-9_][A-Za-z0-9_-]*\%( \+' . s:snip_parts . '\)\=}\%({' . s:snip_parts . '}\)*:\ze .*[^ \t]'
execute 'syntax match carveSnippetDef /^' . s:snippet_def . '/'
      \ . ' contains=carveSnippetName,carveAttrClass,carveAttrKey,carveAttrLang'
" A leaf extension line `::name[label]{attrs}` (C2-B-238) is a one-line block;
" as a lazy line of an open paragraph it is text.
" The label nests brackets two deep and skips an escaped character.
let s:leaf_flat = '\%(\\.\|[^][\\]\)'
let s:leaf_nest = '\%(' . s:leaf_flat . '\|\[' . s:leaf_flat . '*\]\)'
let s:leaf_label = '\%(' . s:leaf_flat . '\|\[' . s:leaf_nest . '*\]\)*'
let s:leaf_ext = '::' . s:ext_name . '\[' . s:leaf_label . '\]\%({[^}]*}\)*\s*$'
execute 'syntax match carveLeafExt /^\s*' . s:leaf_ext . '/ contains=carveLeafExtName,carveInlineAttr'
execute 'syntax match carveLeafExtName /::\zs' . s:ext_name . '\ze\[/ contained'
let s:para_skip = '\%(' . s:interrupt('') . '\|' . s:opener('') . '\|' . s:marker_line
      \ . '\|\^ \+\S\|: \+\S\|+.*|\s*$\|!\[\|\$\$`\|' . s:snippet_def . '\|' . s:leaf_ext
      \ . '\|{{ \+\$[A-Za-z0-9_][A-Za-z0-9_-]* \+}}\s*$\)'
execute 'syntax region carveParagraph start=/^\%(' . s:para_skip . '\)\@!\ze\S/'
      \ . ' end=/^\ze\%(\s*$\|' . s:interrupt('[ \t]*') . '\)/'
      \ . ' keepend transparent contains=@carveInline,carveComment,carveMathDisplay,@Spell'
" One region per marker column. A region ends at an item in its column or
" left of it, at a less indented line, and at a column-0 block opener.
for s:n in s:item_cols
  let s:in = ' \{' . s:n . '}'
  let s:end = '^\ze\%( \{0,' . s:n . '}' . s:marker . ' \+\S\|' . s:opener('') . '\|' . s:interrupt('') . '\)'
        \ . '\|^\s*\n\ze \{0,' . s:n . '}\S'
        \ . (s:n ? '\|^\ze \{0,' . (s:n - 1) . '}\S' : '')
  execute 'syntax region carveListItem' . s:n . ' start=/^\ze' . s:in . s:marker . ' \+\S/'
        \ . ' end=/' . s:end . '/'
        \ . ' transparent contains=TOP,carveParagraph,carveSnippetDef,' . join(map(range(0, s:n), '"carveListItem" . v:val'), ',')
endfor

" Indented blocks that only open inside a list item: at the top level an
" indented `# H` is prose.
execute 'syntax match carveListHeading /^[ \t]\+\%(#\{1,6}\|=\{1,6}\) \+\S.*$/ contained containedin=' . s:item_names
      \ . ' contains=@carveInline,carveTrailingComment,@Spell'
execute 'syntax match carveListDefTerm /^[ \t]\+:: \+\S.*$/ contained containedin=' . s:item_names . ' contains=@carveInline,@Spell'
execute 'syntax match carveListDefBody /^[ \t]\+: \+\S.*$/ contained containedin=' . s:item_names . ' contains=@carveInline,@Spell'

" An image or display math line takes a caption.
execute 'syntax match carveFigureLine /^[ \t]*\%(!' . s:link_label . '\%((' . s:link_dest . s:link_title . ')\|\[[^]]*\]\)\%({[^}]*}\)\=\|\$\$`[^`]*`\)\s*$/'
      \ . ' transparent contains=carveImage,carveReferenceImage,carveCollapsedImage,carveInlineAttr,carveMathDisplay'
      \ . ' nextgroup=carveCaption skipnl'

" ===========================================================================
" BLOCK OPENERS, DEFINED LAST.
"
" Vim gives the LAST-DEFINED item priority when two items can start at the same
" column, and every rule below opens on a character an inline rule also claims:
" ``` on carveCode, *** on carveBold.
" Defined next to the other block rules, all of them lost that tie, which is
" not a cosmetic loss - a fenced block that never opens has no payload, so the
" emphasis rules ran INSIDE the code and coloured `x = *not bold*` bold. That
" is the defect carve-grammars#309 fixed in highlight.js, here on a whole
" family of fences at once. Nothing caught it because no assertion looked
" inside a fence.
"
" So they live here, after every inline rule, and tests/highlight.crv asserts
" both halves: the fence opens, and its payload stays inert.
" ===========================================================================

" Reference, footnote and abbreviation definitions. Defined after carveLink,
" carveFootRef and carveBold, which start at the same column.
syntax match carveRefDef   /^\s*\[[^^][^]]*\]: .*$/ contains=carveRefLabel,carveUrl
syntax match carveFootDef  /^\s*\[\^[^]]\+\]: .*$/  contains=carveFootRef,@carveInline
syntax match carveAbbrDef  /^\s*\*\[[^]]\+\]: .*$/  contains=carveAbbrLabel

" Thematic break: three or more stars. `---`, `___` and spaced runs are text
" in Carve 0.2 (U-044, U-045).
syntax match carveRule /^\s*\*\{3,}\s*$/

" Fenced code blocks: ```lang "Header" [Label] (a `~~~` run is text, U-116)
"
" The start match is the delimiter run alone, under matchgroup=carveCodeFence,
" so the rest of the opener line is region content that carveCodeInfo can
" colour. `\z(` / `\z1` is the code fence closer rule: the same character, at
" least as long as the opener, so a ``` line inside a ```` fence
" is payload.
" An info string that holds a backtick opens no fence (C2-B-118).
syntax region carveCodeBlock
      \ matchgroup=carveCodeFence start=/^\s*\z(`\{3,}\)\%([^`]*`\)\@!/
      \ end=/^\s*\z1`*\s*$/ keepend
      \ contains=carveCodeInfo,carveCodeBody
      \ nextgroup=carveCaption skipnl

" The PAYLOAD is a transparent region from the second line on, so the opener
" groups (carveCodeInfo and what it holds) reach only the opener line: a
" fence-shaped line inside a longer fence is payload (C2-B-109). `keepend` on
" the fence region ends it at the closer.
syntax region carveCodeBody start=/^/ end=/\%$/ contained transparent contains=@NoSpell

" A fence whose language has a Vim syntax file gets that syntax in its body,
" in the style of vim-markdown's g:markdown_fenced_languages. Each entry is a
" fence tag, or `tag=syntax` when the two differ. Set the list to [] to embed
" nothing. Every entry costs a syntax file load per buffer, hence a short
" default.
let s:fenced_default = [
      \ 'bash=sh', 'diff', 'javascript', 'js=javascript', 'json', 'php',
      \ 'py=python', 'python', 'sh', 'ts=typescript', 'typescript', 'yaml',
      \ 'yml=yaml']
" php.vim's top level is HTML and its code lives in a `<?php` region, so a fence
" body without the opener would read as HTML; its own top cluster takes the code.
let s:fenced_extra = {'php': ',@phpClTop'}
let s:fenced_included = {}
for s:entry in get(g:, 'carve_fenced_languages', s:fenced_default)
  let s:tag = matchstr(s:entry, '^[^=]*')
  let s:lang = matchstr(s:entry, '[^=]*$')
  " A carve fence cannot include this file into itself.
  if s:lang ==# 'carve' || s:lang !~# '^\w\+$'
    continue
  endif
  if !has_key(s:fenced_included, s:lang)
    let s:fenced_included[s:lang] = 0
    if !empty(globpath(&runtimepath, 'syntax/' . s:lang . '.vim', 0, 1))
      let s:isk = &l:iskeyword
      unlet! b:current_syntax
      try
        execute 'syntax include @carveFenced_' . s:lang . ' syntax/' . s:lang . '.vim'
        let s:fenced_included[s:lang] = 1
      catch
      endtry
      unlet! b:current_syntax
      " An included file may leave these switched (typescript.vim sets
      " 'iskeyword', sh.vim the syntax iskeyword).
      let &l:iskeyword = s:isk
      syntax iskeyword clear
      syntax case match
      syntax spell toplevel
    endif
  endif
  if !s:fenced_included[s:lang]
    continue
  endif
  let s:pat = escape(s:tag, '\/.*$^~[]')
  for [s:run, s:more] in [['`\{3,}', '`*']]
    execute 'syntax region carveCodeBlock_' . s:lang
          \ . ' matchgroup=carveCodeFence'
          \ . ' start=/^\s*\z(' . s:run . '\)\%([^`]*`\)\@!\ze \=' . s:pat . '\%(\s\|{\|$\)/'
          \ . ' end=/^\s*\z1' . s:more . '\s*$/ keepend'
          \ . ' contains=carveCodeInfo,carveCodeBody_' . s:lang
          \ . ' nextgroup=carveCaption skipnl'
  endfor
  execute 'syntax region carveCodeBody_' . s:lang
        \ . ' start=/^/ end=/\%$/ contained transparent'
        \ . ' contains=@carveFenced_' . s:lang . get(s:fenced_extra, s:lang, '') . ',@NoSpell'
endfor
unlet! s:entry s:tag s:lang s:pat s:run s:more s:isk

syntax match carveCsvField /[^,]\+/ contained
syntax match carveTsvField /[^\t]\+/ contained
syntax match carveCsvSeparator /,/ contained
syntax match carveTsvSeparator /\t/ contained
syntax region carveCsvString start=/\%(^\|,\)\@<="/ skip=/""/ end=/"/ contained
syntax region carveTsvString start=/\%(^\|\t\)\@<="/ skip=/""/ end=/"/ contained
for [s:tag, s:items] in [['csv', 'carveCsvField,carveCsvSeparator,carveCsvString'],
      \ ['tsv', 'carveTsvField,carveTsvSeparator,carveTsvString']]
  for [s:run, s:more] in [['`\{3,}', '`*']]
    execute 'syntax region carveCodeBlock_' . s:tag
          \ . ' matchgroup=carveCodeFence'
          \ . ' start=/^\s*\z(' . s:run . '\)\%([^`]*`\)\@!\ze \=' . s:tag . '\%(\s\|{\|$\)/'
          \ . ' end=/^\s*\z1' . s:more . '\s*$/ keepend'
          \ . ' contains=carveCodeInfo,carveCodeBody_' . s:tag
          \ . ' nextgroup=carveCaption skipnl'
  endfor
  execute 'syntax region carveCodeBody_' . s:tag
        \ . ' start=/^/ end=/\%$/ contained transparent contains=' . s:items . ',@NoSpell'
endfor
unlet! s:tag s:items s:run s:more
syntax sync minlines=50

" The info string after the opening delimiter. Defined after the included
" languages so it wins the tie at the start of the opener's info string.
"
" It has to stay on the OPENER LINE: reachable from the payload it would colour
" a quoted string in the code as a fence title. Its pattern is anchored behind
" a delimiter run, so it stays put even where something reaches it anyway.
syntax match carveCodeInfo /\%(^\s*`\{3,}\)\@<=[^`].*$/ contained
      \ contains=carveCodeLang,carveRawFormat,carveCodeTitle,carveCodeLabel,carveOpenerAttr
syntax match carveCodeLang   /[[:alnum:]_+\/-]\+/ contained
syntax match carveRawFormat  /=\zs[[:alnum:]_+\/-]\+/ contained
syntax match carveCodeTitle  /"\%([^"\\]\|\\.\)*"/ contained
syntax match carveCodeLabel  /\[[^]]*\]/ contained

" A RAW PASSTHROUGH BLOCK (spec PART 9 S11): a code fence whose info string is
" `=FORMAT`. The payload is handed to that format untouched, so it is not Carve
" and carries no inline groups - the same treatment carveCodeBlock gives a code
" payload, under a name of its own because the two are different constructs.
" Defined after carveCodeBlock, whose start pattern also matches this line.
syntax region carveRawBlock
      \ matchgroup=carveCodeFence
      \ start=/^\s*\z(`\{3,}\)\ze\s*=[[:alnum:]_+\/-]\+\s*$/
      \ end=/^\s*\z1`*\s*$/ keepend contains=carveCodeInfo,carveCodeBody

" Display math as a fenced block: ```math
syntax region carveMathBlock
      \ matchgroup=carveCodeFence start=/^\s*\z(`\{3,}\)\zemath\s*$/
      \ end=/^\s*\z1`*\s*$/ keepend contains=carveCodeInfo,carveCodeBody
      \ nextgroup=carveCaption skipnl

" A fence inside a quote. Its body stays code, and it closes on a fence line
" at the same quote depth, or where that quote ends.
for [s:run, s:more] in [['`\{3,}', '`*'], ['\~\{3,}', '\~*']]
  execute 'syntax region carveQuotedCodeBlock matchgroup=carveCodeFence'
        \ . ' start=/^\z([ \t]*>\%( [ \t]*>\)*\) [ \t]*\z(' . s:run . '\).*$/'
        \ . ' end=/^\z1\%( [ \t]*\)\=\z2' . s:more . '\s*$/'
        \ . ' end=/^\%(\z1\%( \|$\)\)\@!/'
        \ . ' keepend contains=carveQuotePrefix,@NoSpell'
endfor
unlet! s:run s:more
syntax match carveQuotePrefix /^[ \t]*>\%( [ \t]*>\)*\%( \|$\)/ contained

" Frontmatter, only at the very top of the file: --- / ---toml / ---json.
" It is defined at the end of this file.

" ===========================================================================
" Highlight links to standard groups (colorscheme-agnostic).
" ===========================================================================
highlight default link carveHeading1 Title
highlight default link carveHeading2 Title
highlight default link carveHeading3 Title
highlight default link carveHeading4 Title
highlight default link carveHeading5 Title
highlight default link carveHeading6 Title

highlight default link carveComment       Comment
highlight default link carveTrailingComment Comment
highlight default link carveCommentInline  Comment
highlight default link carveCommentDelim   Comment
highlight default link carveCommentBlock   Comment
highlight default link carveCommentFence   Comment
highlight default link carveTodo           Todo

highlight default link carveFrontmatter      PreProc
highlight default link carveFrontmatterFence Delimiter

highlight default link carveRule           Statement
highlight default link carveBlockquote     Normal
highlight default link carveCaption        Special

highlight default link carveListBullet     Statement
highlight default link carveListNumber     Statement
highlight default link carveListTask       Statement
highlight default link carveTaskMark       Special
highlight default link carveDefTerm        Type
highlight default link carveDefBody        Normal

highlight default link carveCodeBlock      String
highlight default link carveCodeFence      Delimiter
highlight default link carveCodeInfo       Special
highlight default link carveCodeLang       Type
highlight default link carveRawBlock       String
highlight default link carveRawFormat      PreProc
highlight default link carveCodeTitle      String
highlight default link carveCodeLabel      Identifier

highlight default link carveMathBlock      Number
highlight default link carveMathInline     Number
highlight default link carveMathDisplay    Number
highlight default link carveMathDelim      Delimiter
highlight default link carveLiteralInline  String
highlight default link carveLiteralDelim   Delimiter

highlight default link carveFigureGroup     NONE
highlight default link carveFigureGroupFence Type
highlight default link carveDivFence       Delimiter
highlight default link carveLineBlock      Type
highlight default link carveLocalHardBreak Type
highlight default link carveFencedQuote    Comment
highlight default link carveAdmonition     Keyword
highlight default link carveDivTitle       String
highlight default link carveDivLabel       Identifier

highlight default link carveTable          Normal
highlight default link carveTableHeader    Title
highlight default link carveTableCellAttr  PreProc
highlight default link carveTableSep       Delimiter
highlight default link carveTableContinuation Normal

highlight default link carveRefDef         Identifier
highlight default link carveFootDef        Identifier
highlight default link carveAbbrDef        Identifier
highlight default link carveRefLabel       Identifier
highlight default link carveAbbrLabel      Identifier

highlight default link carveBlockAttr      PreProc
highlight default link carveInlineAttr     PreProc
highlight default link carveOpenerAttr     PreProc
highlight default link carveOpenerAttrValue String
highlight default link carveOpenerAttrLang  Special
highlight default link carveAttrId         Identifier
highlight default link carveAttrClass      Type
highlight default link carveAttrKey        Identifier
highlight default link carveAttrLang       Special

highlight default link carveEscape         Special
highlight default link carveHardBreak      Special
highlight default link carveItalic         Italic
highlight default link carveBold           Statement
highlight default link carveUnderline      Underlined
highlight default link carveStrike         Comment
highlight default link carveHighlight      Search
highlight default link carveSuper          Special
highlight default link carveSub            Special
highlight default link carveBoldItalic     Statement
highlight default link carveForcedItalic    Italic
highlight default link carveForcedBold      Statement
highlight default link carveForcedUnderline Underlined
highlight default link carveForcedStrike    Comment
highlight default link carveForcedHighlight Search
highlight default link carveDelim          Delimiter
highlight default link carveCsvField       Identifier
highlight default link carveTsvField       Identifier
highlight default link carveCsvSeparator   Operator
highlight default link carveTsvSeparator   Operator
highlight default link carveCsvString      String
highlight default link carveTsvString      String

highlight default link carveCode           String
highlight default link carveRawInline      String

highlight default link carveLink           Underlined
highlight default link carveLinkUrl        Underlined
highlight default link carveLinkRef        Identifier
highlight default link carveImage          Identifier
highlight default link carveReferenceImage Identifier
highlight default link carveCollapsedImage Identifier
highlight default link carveAutolink       Underlined
highlight default link carveCrossRef       Underlined
highlight default link carveUrl            Underlined
highlight default link carveSpan           Normal
highlight default link carveExtInline      Function
highlight default link carveLeafExt         Delimiter
highlight default link carveLeafExtName     Function

highlight default link carveFootRef        Identifier
highlight default link carveFootInline     Identifier
highlight default link carveFootDef        Identifier

highlight default link carveMention        Identifier
highlight default link carveTag            Tag

highlight default link carveSnippetDef         Special
highlight default link carveSnippetUse         Special
highlight default link carveSnippetName        Identifier
highlight default link carveIncludeDelim       Special
highlight default link carveIncludePath        String
highlight default link carveIncludeSection     Label
highlight default link carveIncludeOption      Delimiter
highlight default link carveIncludeOptionName  Identifier
highlight default link carveIncludeOptionValue Constant

highlight default link carveSymbol         Constant
highlight default link carveTypography      Special

highlight default link carveCitation       Special
highlight default link carveCitationDelim  Delimiter
highlight default link carveCitationKey    Identifier
highlight default link carveCallout        Number

highlight default link carveCriticIns      DiffAdd
highlight default link carveCriticDel      DiffDelete
highlight default link carveCriticCom      Comment
highlight default link carveCriticDelim    Delimiter

" Italic is not a default group everywhere; define it if missing.
if !hlexists('Italic')
  highlight default Italic term=italic cterm=italic gui=italic
endif


syntax region carveLineVerbatim matchgroup=carveDelim
      \ start=/\%(\$\{1,2}\|!\)\?\z(`\+\)\%(`\)\@!/
      \ end=/\%(`\)\@<!\z1\%(`\)\@!\|$/ contained keepend contains=@NoSpell
highlight default link carveLineVerbatim String

" Defined last, because carveRule claims the same three dashes. Without a
" closer the frontmatter runs to the end of the buffer (carve#5016).
syntax region carveFrontmatter matchgroup=carveFrontmatterFence
      \ start=/\%^---\%( \=[[:alnum:]]\+\)\=[ \t]*$/ end=/^---[ \t]*$/ keepend contains=@NoSpell

let b:current_syntax = 'carve'

let &cpo = s:save_cpo
unlet s:save_cpo
