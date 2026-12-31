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

syntax spell toplevel

" Vim takes memory for a match by the size of the pattern. glibc gives it back to the
" system after each match, which makes the large patterns below up to ten times slower,
" unless the process has freed a bigger block before. This match is that block.
call match('', '\%#=2' . repeat('[a-c]\@=\|', 2000) . 'x')

" ---------------------------------------------------------------------------
" Comments: %% line, text %% trailing, and %%% ... %%% fenced block.
" ---------------------------------------------------------------------------
" A `%%` opens a comment at the start of a line (after any indentation) or
" after a space or a tab. Glued (`50%% off`) it is literal text.
syntax match carveComment /\%(^\|[ \t]\)\@1<=%%.*$/ contains=carveTodo,@Spell
syntax match carveTrailingComment /[ \t]\@1<=%%.*$/ contained contains=carveTodo,@Spell
" `%%% TODO` opens a comment block. Only a bare run of at least the opener's
" length closes it (C2-B-109, C2-B-110).
syntax region carveCommentBlock matchgroup=carveCommentFence
      \ start=/^\s*\z(%\{3,}\).*$/ end=/^\s*\z1%*\s*$/ contains=carveTodo,@Spell
syntax keyword carveTodo contained TODO FIXME XXX NOTE

" ---------------------------------------------------------------------------
" Line shapes shared by the paragraph and list item contexts below.
" ---------------------------------------------------------------------------
" A list marker, with an optional glued attribute block (`-{.c} item`): one to
" nine digits, a letter or a well-formed roman numeral (C2-B-036). Only an
" uppercase one with a dot needs two spaces (C2-B-040). indent/carve.vim has
" the same patterns. The braces are checked up to their first key only: the full
" grammar of `s:attr_run` doubles the cost of an edit.
let s:lower = '\%(\l\|\%(\l\{2,9}[.)]\)\@=m\{0,3}\%(cm\|cd\|d\=c\{0,3}\)\%(xc\|xl\|l\=x\{0,3}\)\%(ix\|iv\|v\=i\{0,3}\)\)'
let s:upper = '\%(\u\|\%(\u\{2,9}[.)]\)\@=M\{0,3}\%(CM\|CD\|D\=C\{0,3}\)\%(XC\|XL\|L\=X\{0,3}\)\%(IX\|IV\|V\=I\{0,3}\)\)'
let s:marker_attr = '\%({ *\%([#.:]\|[[:alpha:]_][[:alnum:]_-]*=\|\a[[:alnum:]_-]*[ }]\@=\)[^}]*}\)\='
let s:marker_one = '\%([-*]\|\%(\d\{1,9}\|' . s:lower . '\)[.)]\|' . s:upper . ')\|\.\%( \+\. \)\@!\)' . s:marker_attr
let s:marker_two = s:upper . '\.' . s:marker_attr
let s:marker = '\%(' . s:marker_one . '\|' . s:marker_two . '\%(  \)\@=\)'
" A list marker and task box in front of a code fence. There may be several.
let s:fence_lead = '\%(\%(' . s:marker_one . ' \|' . s:marker_two . '  \)\%( *\|\[[ xX_\/!>?-]\] \+\)\)'
let s:line_lead = '^[ \t]*\%(\%(> \|' . s:fence_lead . '\)[ \t]*\)*'
" A line of paragraph text, by its first characters. It holds the lines below it
" as text unless they interrupt a paragraph.
let s:text = '\%(' . s:marker . ' \+\S\)\@!\%([^-*#=>|:%`{^.+[ \t]\|\*[^*[ \t]\|`[^`]'
      \ . '\|+\%(.*|\s*$\)\@!\|\%(^\*\=\[[^^][^]]*\]: \|^\[\^[^]]\+\]: \+[-*#=>|:%`]\|\[[ xX_\/!>?-]\] \+\S\)\@!\*\=\[\)'
let s:item_text = '^[ \t]*\%(' . s:fence_lead . '\)'
let s:marker_line = '[ \t]*' . s:marker . ' \+\S'
" A run of glued valid attribute blocks (C2-I-028 to C2-I-034). A bare key never
" starts with `_` (C2-I-031), so `{_x}` is a braced underline, not a block.
let s:attr_value = '\%("\%([^"\\]\|\\.\)*"\|''\%([^''\\]\|\\.\)*''\|[^ \t"''\\|}]\+\)'
let s:attr_part = '\%(#[[:alnum:]_-]\+\|\.[[:alnum:]_-]\+'
      \ . '\|:\%([[:alnum:]]\+\%(-[[:alnum:]]\+\)*\)\='
      \ . '\|[[:alpha:]][[:alnum:]_-]*\%(=' . s:attr_value . '\)\='
      \ . '\|_[[:alnum:]_-]*=' . s:attr_value . '\)'
let s:attr_run = '\%({ *' . s:attr_part . '\%( \+' . s:attr_part . '\)* *}\)\+'
" One step inside a cell: a pipe in an escape or a code span is no separator. A
" span of up to nine backticks closes at a run of its length, any other run is
" text. `s:interrupt` stands in patterns that use the back references themselves.
let s:cell_step = '\%(\%(\\.\|'
for s:n in range(1, 9)
  let s:in = '`\{' . s:n . '}`\@!'
  let s:cell_step .= s:in . '.\{-1,}`\@1<!' . s:in . '\|'
endfor
" `s:cell_part` takes plain text as a whole, which a long row needs.
let s:cell_part = s:cell_step . '`\+\|[^`|\\]\+\)\@>\)'
let s:cell_step .= '`\+\|[^`|\\]\)\@>\)'
" A table row ends in an unescaped pipe, behind which only attribute blocks and
" a `%%` comment may follow (C2-B-166 to C2-B-169).
let s:row_cells = '\%(' . s:cell_part . '\||\)*|'
let s:row_tail = '\%( \=' . s:attr_run . '\)\=\%(\s\+%%[^|]*\)\=\s*$'
let s:row = '|' . s:row_cells . s:row_tail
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
        \ . '\|' . a:i . s:row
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
" An indented heading directly under text is part of that text, so it needs a
" blank line, an attribute or comment line, or the end of a block above it. It
" may follow another indented heading, but one that stands deeper continues it.
let s:head_lead = '^\%([ \t]\+[#=]\@=\%(\%(\%^\|^[ \t]*\%({[^}]*}\s*\|%%.*\|:\{3,}.*\|`\{3,}\s*\|\*\{3,}\s*\||.*|\s*\%(%%.*\)\=\)\=\n\)[ \t]*\)\@<=\)\='
" A pattern looks back one line only, so a heading leads to the one below it.
" The closing line of a metadata block leads to one as well.
let s:head_above = '^---[ \t]*\n[ \t]*\|' . join(map(range(1, 8), '"^ \\{" . v:val . "}[#=]\\{1,6} .*\\n \\{1," . v:val . "}"'), '\|')
for s:n in range(1, 6)
  let s:head = '\%(#\{' . s:n . '}\|=\{' . s:n . '}\) \+\S\@=.*$/'
        \ . ' contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell'
        \ . ' nextgroup=carveHeading1,carveHeading2,carveHeading3,carveHeading4,carveHeading5,carveHeading6,carveHeadingMore skipnl'
  execute 'syntax match carveHeading' . s:n . ' /' . s:head_lead . s:head
  execute 'syntax match carveHeading' . s:n . ' contained /^ \+\%(' . s:head_above . '\)\@<=' . s:head
endfor
unlet s:head_lead s:head_above s:head s:n
" An indented line below a heading continues it, unless it interrupts a paragraph.
execute 'syntax match carveHeadingMore contained /^\%([ \t]\@=\%(^[ \t]\+[#=]\{1,6} .*\n\)\@<!\)\@=\%(' . s:interrupt('[ \t]*') . '\|[ \t]*[#=]\{1,6} \)\@![ \t]\+\S.*$/'
      \ . ' contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell'
      \ . ' nextgroup=carveHeadingMore,carveQuoteBelowHeading,carveQuotedCodeBlock,carveQuotedComment skipnl'

" ---------------------------------------------------------------------------
" Block attributes: {#id .class key=value} on their own line.
" ---------------------------------------------------------------------------
execute 'syntax match carveBlockAttr /^\s*\%({[^}]*}\|' . s:attr_run . '\)\s*$/'
      \ . ' contains=carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang'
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
syntax match carveBlockquote /^[ \t]*>\( \|$\).*$/ contains=carveQuotedTable,carveQuotedDivFence,@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
" Below a line of text the marker is mostly text, so it and its blocks stay plain there.
" The same goes for an indented one below a term.
let s:not_text = '\%(' . s:item_text . '*' . s:text . '.*\n\)\@<!'
execute 'syntax match carveBlockquote /\%#=1^\%([ \t]*>\)\@=' . s:not_text . '\%(\%(^:: .*\n\)\@<=[ \t]\)\@![ \t]*>\( \|$\).*$/'
      \ . ' contains=carveQuotePrefix,@carveQuoted,@carveInline,carveLineVerbatim,carveTrailingComment,@Spell nextgroup=carveCaption skipnl'
execute 'syntax match carveQuoteBelowHeading contained /^>\( \|$\).*$/'
      \ . ' contains=carveQuotePrefix,@carveQuoted,@carveInline,carveLineVerbatim,carveTrailingComment,@Spell nextgroup=carveCaption skipnl'
" A caption belongs to the block above it: a table, a code block, a quote, an
" image or display math line, a figure group. It is reachable only through
" those blocks' nextgroup, so a `^ ` line after a paragraph, a heading, a list
" item or at the start of the document stays prose.
syntax match carveCaption    /^[ \t]*\^ \+\S\@=.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveListCaption /^[ \t]\+\^ \+\S\@=.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell

" Blocks inside a quote, after its `> ` markers.
let s:quoted = '\%(^\%([ \t]*>\%( \|$\)\)\+[ \t]*\)\@<='
let s:quoted_open = s:quoted . '\%(^[ \t]*\%(> \)\+' . s:text . '.*\n[ \t>]*\)\@<!'
let s:quoted_block = s:quoted . '\%(^[ \t]*\%(' . s:fence_lead . '*> \)\+' . s:fence_lead . '*' . s:text . '.*\n[ \t>]*\)\@<!'
execute 'syntax match carveQuotedHeading /[#=]\@=' . s:quoted_block . '\%(#\{1,6}\|=\{1,6}\) \+\S.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell'
execute 'syntax match carveQuotedListMarker /\%#=1[ \t]\@1<=[-*.[:alnum:]]\@=' . s:quoted_open . s:marker . '\ze \+\S/ contained nextgroup=carveQuotedTaskMark,@carveBehindMarker skipwhite'
execute 'syntax match carveQuotedTaskMark /\%(\S \|' . s:marker_two . '  \)\@60<=\[[ xX\-_\/!>?]\]\ze \+[ \t]*\S/ contained nextgroup=@carveBehindMarker skipwhite'
execute 'syntax match carveQuotedDefTerm /:\@=' . s:quoted_block . ':: \+\S.*$/ contained contains=@carveInline,carveTrailingComment,@Spell'
execute 'syntax match carveQuotedTable /' . s:quoted . s:row . '/ contained contains=carveTableSep,carveTableHeader,carveTableCellAttr,carveTableText,carveTableComment,carveTableSpan,@carveInlineRow,@Spell'
execute 'syntax match carveQuotedDivFence /' . s:quoted . ':\{3,}.*$/ contained contains=carveAdmonition,carveDivTitle,carveDivLabel,carveOpenerAttr'
execute 'syntax match carveQuotedRule /' . s:quoted . '\*\{3,}\s*$/ contained'
syntax cluster carveQuoted contains=carveQuotedRule,carveQuotedHeading,carveQuotedListMarker,carveQuotedDefTerm,carveQuotedTable,carveQuotedDivFence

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
execute 'syntax match carveListBullet /^\s*[-*]' . s:marker_attr . ' \+\S\@=/me=e-1 contains=carveInlineAttr nextgroup=@carveBehindMarker skipwhite'
execute 'syntax match carveListNumber /^\s*[-*]\@!' . s:marker . ' \+\S\@=/me=e-1 contains=carveInlineAttr nextgroup=@carveBehindMarker skipwhite'
" A task box stands directly behind the required space of any marker (C2-B-046).
execute 'syntax match carveListTask /^\s*\%(' . s:marker_one . ' \|' . s:marker_two . '  \)\[[ xX\-_\/!>?]\]\ze \+[ \t]*\S/'
      \ . ' contains=carveListBullet,carveListNumber,carveTaskMark nextgroup=@carveBehindMarker skipwhite'
" An item may start with a block: `- - a`, `- = H`, `> - | a |`. Its rules have no
" line anchor, so only the `nextgroup` of a marker leads to them.
for [s:group, s:pattern] in [['carveListBullet', '[-*]' . s:marker_attr . ' \+\S\@=/me=e-1'],
      \ ['carveListNumber', '[-*]\@!' . s:marker . ' \+\S\@=/me=e-1'],
      \ ['carveListTask', '\%(' . s:marker_one . ' \|' . s:marker_two . '  \)\[[ xX\-_\/!>?]\]\ze \+[ \t]*\S/']]
  execute 'syntax match carveBehind' . s:group[5:] . ' /\%#=1[ \t]\@1<=' . s:pattern . ' contained'
        \ . ' contains=carveInlineAttr,carveTaskMark nextgroup=@carveBehindMarker skipwhite'
endfor
unlet s:group s:pattern
syntax match carveBehindHeading /\%(#\{1,6}\|=\{1,6}\) \+\S.*$/ contained contains=@carveInline,carveLineVerbatim,carveTrailingComment,@Spell
syntax match carveBehindDefTerm /:: \+\S.*$/ contained contains=@carveInline,carveTrailingComment,@Spell nextgroup=carveListDefTerm,carveListDefRest skipnl skipempty
syntax match carveBehindQuotePrefix />\%( \|$\)/ contained nextgroup=@carveBehindMarker skipwhite
syntax match carveBehindDivFence /:\{3,}.*$/ contained contains=carveTrailingComment,carveAdmonition,carveDivTitle,carveDivLabel,carveOpenerAttr
execute 'syntax match carveBehindAttr /' . s:attr_run . '\s*$/ contained'
      \ . ' contains=carveOpenerAttrValue,carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang'
syntax match carveBehindRule /\*\{3,}\s*$/ contained
syntax cluster carveBehindMarker contains=carveBehindListBullet,carveBehindListNumber,carveBehindListTask,carveBehindHeading,carveBehindDefTerm,carveBehindQuotePrefix,carveBehindTable,carveBehindDivFence,carveBehindRule,carveBehindLeafExt,carveBehindAttr,carveBehindComment,carveBehindQuotedComment,carveBehindLineBlock
unlet s:lower s:upper s:marker_attr s:marker_one s:marker_two
syntax match carveTaskMark   /\[[ xX\-_\/!>?]\]/ contained

" Definition lists: '::' term then ':' definition.
syntax match carveDefTerm /^:: \+\S\@=.*$/ contains=@carveInline,carveTrailingComment,@Spell
" A `:` line is a description only below a term; a lazy or a lone one is
" paragraph text (markup-carve/carve#3493).
" The list runs from its term over descriptions, blank and indented lines.
syntax region carveDefList start=/^\ze:: \+\S/ end=/^\ze\%(::\= \)\@!\S/
      \ transparent contains=TOP
syntax match carveDefMarker /^\s*:\ze\s/ contained nextgroup=@carveBehindMarker skipwhite
syntax match carveDefBody /^:\s\+\S\@=.*$/ contained containedin=carveDefList contains=carveDefMarker,@carveInline,@Spell

" A lone `+` line is text in Carve 0.2 (U-014 to U-017): there is no
" continuation marker to color.

" ---------------------------------------------------------------------------
" Math spans: inline $`..` and display $$`..`  (the ```math BLOCK is
" defined with the other fenced blocks, at the end of this file).
" ---------------------------------------------------------------------------
" A verbatim span opens with a whole backtick run and closes at the next run of
" the same length; without one the run is text (C2-I-014 to C2-I-017). The NFA
" engine misses some matches that mix a lookbehind and a back reference.
let s:run = '\z(\(`\+\)\)`\@!'
let s:run_close = '.\{-}`\@1<!\1`\@!'
let s:run_start = s:run . '\%(' . s:run_close . '\)\@='
let s:run_end = '`\@1<!\z1`\@!'
execute 'syntax region carveMathInline matchgroup=carveMathDelim'
      \ . ' start=/\%#=1\$' . s:run_start . '/ end=/' . s:run_end . '/ oneline keepend contains=@NoSpell nextgroup=carveElementAttr'
" Display math may run over many lines, and a lookahead that far would go stale
" on edits. So an unmatched opener colors the rest of its paragraph.
let s:math_display = ' matchgroup=carveMathDelim start=/\$\$' . s:run . '/ end=/' . s:run_end . '/'
      \ . ' end=/^\ze\%(\s*$\|' . s:interrupt('[ \t]*') . '\)/ keepend contains=@NoSpell nextgroup=carveElementAttr'
execute 'syntax region carveMathDisplay' . s:math_display
" In a list the next marker ends the paragraph.
execute 'syntax region carveListMathDisplay contained containedin=' . s:item_names . ',' . substitute(s:item_names, 'carveListItem', 'carveFigureItem', 'g')
      \ . s:math_display . ' end=/^\ze' . s:marker_line . '/'

" Inline literal: !`...` -- a `!` prefix on a verbatim span, mirroring the
" $`...` math prefix. Renders as literal prose (no <code>). The `!` start is
" leftmost, so it wins over carveCode (which starts at the backtick); carveImage
" (!\[) is unaffected since the literal requires a backtick after the `!`.
execute 'syntax region carveLiteralInline matchgroup=carveLiteralDelim'
      \ . ' start=/\%#=1!' . s:run_start . '/ end=/' . s:run_end . '/ oneline keepend contains=@NoSpell nextgroup=carveElementAttr'

" The opener heads an attribute run may end (`code_fence_opener` and
" `div_opener` in the spec's data/line-shapes.json).
let s:title = '"\%([^"\\]\|\\.\)*"'
let s:label = '\[[^]]*\]'
let s:tail = '\%( \+' . s:title . '\)\=\%( \+' . s:label . '\)\= *'
let s:code_head = '^\s*\%(' . s:fence_lead . '\|: \+\|\[\^[^]]\+\]: \+\)*`\{3,}\%([^`]*`\)\@! \=\%([#+./[:alnum:]_-]\+' . s:tail
      \ . '\|' . s:title . '\%( \+' . s:label . '\)\= *\|' . s:label . ' *\)\='
let s:div_head = s:line_lead . ':\{3,}\%( *[[:alnum:]_-]\+' . s:tail
      \ . '\| \+' . s:title . '\%( \+' . s:label . '\)\= *\| \+' . s:label . ' *\| \+\)'

" ---------------------------------------------------------------------------
" Divs / admonitions: ::: type "title" [label] ... :::
" ---------------------------------------------------------------------------
syntax match carveDivFence /^\s*:\{3,}.*$/
      \ contains=carveAdmonition,carveDivTitle,carveDivLabel,carveOpenerAttr
syntax keyword carveAdmonition contained note tip warning danger info success example quote
syntax match carveDivTitle /"\%([^"\\]\|\\.\)*"/ contained
syntax match carveDivLabel /\[[^]]*\]/ contained

" Sigil openers take priority over the generic div fence.
" The body of a line block is opaque to block openers (C2-B-123).
syntax region carveLineBlockBody transparent keepend matchgroup=carveLineBlock
      \ start=/^\s*\z(:\{3,}\) \+|\s*$/ matchgroup=carveDivFence end=/^\s*\z1:*\s*$/
      \ contains=@carveInline,carveCommentBlock,carveMathDisplay,@Spell
" In a list item, a line left of the opener ends a line block. The column of the
" item is not always known, so an open block must not run into the next item.
execute 'syntax region carveLineBlockBody contained transparent keepend matchgroup=carveLineBlock'
      \ . ' containedin=' . s:item_names . ',' . substitute(s:item_names, 'carveListItem', 'carveFigureItem', 'g')
      \ . ' start=/^\z(\s\+\)\z(:\{3,}\) \+|\s*$/ matchgroup=carveDivFence end=/^\s*\z2:*\s*$/'
      \ . ' end=/^\ze\z1\@!\s*\S/ contains=@carveInline,carveCommentBlock,carveMathDisplay,@Spell'
" A comment that is still open ends with its item, at a line that is not indented
" past the marker. Its bare closer may stand at any indent (C2-B-109). An opener
" that is not indented past the marker belongs to an outer item.
for s:n in s:item_cols
  execute 'syntax region carveListCommentBlock contained matchgroup=carveCommentFence'
        \ . ' containedin=carveListItem' . s:n . ',carveFigureItem' . s:n
        \ . ' start=/^ \{' . (s:n + 1) . ',}\z(%\{3,}\).*$/ end=/^\s*\z1%*\s*$/'
        \ . ' end=/^\%(\s*\z1%*\s*$\)\@!\ze \{0,' . s:n . '}\S/ contains=carveTodo,@Spell'
endfor
syntax match carveLocalHardBreak /^\s*:\{3,} \+\\\s*$/

" The FENCED BLOCK QUOTE (`::: >`) is the third member of that family
" (markup-carve/carve#1718). It builds the block quote the marker-prefixed
" form builds, written without a marker on every line, so it links to the
" quote group rather than to Type: the sigil is the only thing on the line
" saying which container opened.
syntax match carveFencedQuote    /^\s*:\{3,} \+>\s*$/

" C2-B-109/125: the innermost matching div consumes the closer. Let
" contained fences finish first, even when their payload looks like a
" closer. TOP excludes the named groups, so nested figures are plain divs.
let s:div_body = ' contains=TOP,carveFigureGroup,carveFrontmatter,carveParagraph,carveSnippetDef,@carveListItems'
let s:div_end = ' end=/^\s*\z1:*\s*$/'
execute 'syntax region carveNestedDiv contained transparent matchgroup=carveDivFence'
      \ . ' start=/^\s*\z(:\{3,}\)\ze\%([A-Za-z0-9_ -]\|\s*$\)/' . s:div_end . s:div_body
      \ . ' containedin=carveFigureGroup,carveNestedDiv'
" Keep the opener highlight of sigil divs. Only a line block is opaque
" to nested block openers (C2-B-123/124).
for [s:sigil, s:group] in [['|', 'carveLineBlock'], ['\\', 'carveLocalHardBreak'], ['>', 'carveFencedQuote']]
  let s:body = s:sigil ==# '|' ? ' contains=@carveInline,carveCommentBlock' : s:div_body
  execute 'syntax region carveNestedDiv contained transparent matchgroup=' . s:group
        \ . ' start=/^\s*\z(:\{3,}\) \+' . s:sigil . '\s*$/ matchgroup=carveDivFence'
        \ . s:div_end . s:body . ' containedin=carveFigureGroup,carveNestedDiv'
endfor
unlet s:sigil s:group s:body
" Keep the opener tail available to the usual title, label and attribute rules.
" Check the adjacent colon first to avoid rescanning long body lines.
syntax match carveDivFence /:\@1<=\%(^\s*:\{3,}\)\@<=[^:].*$/ contained
      \ containedin=carveNestedDiv,carveFigureGroup
      \ contains=carveAdmonition,carveDivTitle,carveDivLabel,carveOpenerAttr

" A title or label makes figure a plain div. Attributes alone do not
" (C2-B-127/255). Keep the bare kind under the fence highlight.
execute 'syntax region carveFigureGroup matchgroup=carveFigureGroupFence'
      \ . ' start=/^\s*\z(:\{3,}\)\%( *figure\s*$\|\ze *figure *' . s:attr_run . '\s*$\)/'
      \ . s:div_end . s:div_body . ' nextgroup=carveCaption skipnl'
execute 'syntax region carveMathDisplay contained containedin=carveFigureGroup,carveNestedDiv' . s:math_display
unlet s:div_body s:div_end

" ---------------------------------------------------------------------------
" Tables: | cell | with |= headers, alignment and span markers.
" ---------------------------------------------------------------------------
syntax match carveTableSep    /[|]/ contained
" The header marker is defined after the pipe so it wins at the same column. In
" front of any other character the `=` is text, as in `|=SUM(A1)|` (C2-B-171).
syntax match carveTableHeader /|=\ze[ \t{<>?~|]/ contained
" The cell's attribute block is glued to `|` or `|=`; alignment is its first
" token (`|={>} a |`, `|{< .x} b |`). A glued `|=<` is cell text (U-056).
syntax match carveTableCellAttr /\%(|=\=\)\@<={[^}]*}/ contained
" A comment hides the rest of its cell only.
execute 'syntax match carveTableComment /[ \t]\zs%%' . s:cell_part . '*/ contained contains=carveTodo,@Spell'
" A cell that holds only `<` or `^` joins the one on its left or above it (C2-B-172).
" In the first column, the first row or the first body row it joins nothing and is text
" (C2-B-173, C2-B-174). The number of cells in the row above is not compared, and a
" row below a comment line counts as one with a row above.
let s:cell_lead = '\%(\%(\\\\|\|\\\@1<!|\)\%(=[ \t{]\@=\)\=\%({[^}]*}\)*\s*\)'
execute 'syntax match carveTableSpan /\%([<^]\s*|\)\@=' . s:cell_lead . '\@200<=\%(\^\|\%(^[^|]*' . s:cell_lead . '\)\@100<!<\)/ contained'
" The `^` of a row without one above it. That is checked once per row.
execute 'syntax match carveTableNoSpan /\%(\^\s*|\)\@=' . s:cell_lead . '\@200<=\^/ contained transparent contains=NONE'
let s:table_lead = '^[ \t]*\%(\%(> \|' . s:fence_lead . '\|: \+\|\[\^[^]]\+\]: \+\)[ \t]*\)*'
let s:head_row = '\%(|=[ \t{<>?~|]\@=\%(' . s:cell_step . '\)*\)\+|\s*'
let s:first_row = '\%(.\{5000}\)\@!\%(\%(' . s:table_lead . '\%([|+].*|.*\|%%%\@!.*\)\n[ \t>]*\)\@<!\|\%(' . s:table_lead . s:head_row . '\n[ \t>]*\)\@<=\%(' . s:head_row . '$\)\@!\)'
" The NFA engine misses a row behind this check. The other one runs out of memory (E363)
" on rows of a few thousand cells, so a longer line takes the general rule.
let s:row_groups = ' contains=carveTableSep,carveTableHeader,carveTableCellAttr,carveTableText,carveTableComment,carveTableSpan,@carveInlineRow,@Spell'
let s:first_groups = substitute(s:row_groups, 'carveTableSpan', '&,carveTableNoSpan', '')
let s:row_next = ' nextgroup=carveCaption,carveTableRowContinuation skipnl'
execute 'syntax match carveTable /^\s*' . s:row . '/' . s:row_groups . s:row_next
execute 'syntax match carveTable /\%#=1^\s*|\@=' . s:first_row . s:row . '/' . s:first_groups . s:row_next
execute 'syntax match carveBehindTable contained /' . s:row . '/' . s:first_groups . ' nextgroup=carveListCaption,carveTableRowContinuation skipnl'
execute 'syntax match carveQuotedTable /\%#=1|\@=' . s:quoted . s:first_row . s:row . '/ contained' . s:first_groups
unlet s:cell_lead s:table_lead s:head_row s:first_row s:row_groups s:first_groups s:row_next
" A GFM separator row is an ordinary row in Carve 0.2 (U-055).

" A TABLE CONTINUATION ROW: `+` then cells, ending in a pipe
" (`continuation_row = '+', table_cell, {'|', table_cell}, '|', newline`).
" It merges into the cell above it, so it is a table row and not a list item -
" which is what the bullet rule used to make of it. Defined after carveTable so
" the two never race, and it carries the same contained groups so its cells and
" pipes highlight the way every other row's do.
" Its `+` has a color only below a row, since without a table it is text.
for [s:group, s:mark] in [['carveTableContinuation', ''], ['carveTableRowContinuation contained', 'carveTableContinuationMarker,']]
  execute 'syntax match ' . s:group . ' /^\s*+' . s:row_cells . '\s*$/ contains=' . s:mark
        \ . 'carveTableSep,carveTableHeader,carveTableCellAttr,carveTableText,@carveInlineRow,@Spell'
        \ . ' nextgroup=carveCaption,carveTableRowContinuation skipnl'
endfor
unlet s:group s:mark
syntax match carveTableContinuationMarker /^\s*+/ contained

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
" Flanking: an opener follows neither a letter, a digit nor its own delimiter
" and precedes a non-space that is not the delimiter again; a closer follows a
" non-space and precedes no letter or digit. So `snake_case_name`, `a/b/c`,
" `2*3*4`, `key=value=x`, `==x==` and the slashes of a URL stay literal. A run
" that holds its own delimiter between two letters or digits is text as well,
" as in `/usr/bin/` (C2-I-053).
" `=` also never opens before `>`, the tail of the `=>` and `==>` arrows.
"
" A run may cross ONE line break: the start looks ahead for a closer on its
" own line or the next, so an opener with no closer opens nothing.
" In front of an opener only letters and digits count, behind a closer combining
" marks as well.
let s:wordch = '[[:alnum:]'
      \ . '\u00aa\u00b5\u00ba\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u02c1\u02c6-\u02d1\u02e0-\u02e4\u02ec\u02ee'
      \ . '\u0370-\u0374\u0376-\u037d\u037f\u0386\u0388-\u03f5\u03f7-\u03ff\u0400-\u0481\u048a-\u052f'
      \ . '\u05d0-\u05f2\u0620-\u064a\u0660-\u0669\u066e\u066f\u0671-\u06d3\u06d5\u06e5\u06e6\u06ee-\u06fc'
      \ . '\u06ff\u0904-\u0939\u093d\u0950\u0958-\u0961\u0966-\u096f\u0971-\u0980\u0985-\u09b9\u09bd\u09ce'
      \ . '\u09dc-\u09e1\u09e6-\u09f1\u09f4-\u09f9\u09fc\u0a05-\u0a39\u0a59-\u0a6f\u0a72-\u0a74\u0a85-\u0ab9'
      \ . '\u0abd\u0ad0-\u0ae1\u0ae6-\u0aef\u0af9\u0b05-\u0b39\u0b3d\u0b5c-\u0b61\u0b66-\u0b6f\u0b71-\u0b77'
      \ . '\u0b83-\u0bb9\u0bd0\u0be6-\u0bf2\u0c05-\u0c39\u0c3d\u0c58-\u0c61\u0c66-\u0c6f\u0c78-\u0c7e\u0c80'
      \ . '\u0c85-\u0cb9\u0cbd\u0cdc-\u0ce1\u0ce6-\u0cf2\u0d04-\u0d3a\u0d3d\u0d4e\u0d54-\u0d56\u0d58-\u0d61'
      \ . '\u0d66-\u0d78\u0d7a-\u0d7f\u0d85-\u0dc6\u0de6-\u0def\u0e01-\u0e30\u0e32\u0e33\u0e40-\u0e46'
      \ . '\u0e50-\u0e59\u0e81-\u0eb0\u0eb2\u0eb3\u0ebd-\u0ec6\u0ed0-\u0edf\u1100-\u11ff\u1e00-\u1eff'
      \ . '\u3041-\u3096\u309d-\u309f\u30a1-\u30fa\u30fc-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uac00-\ud7a3'
      \ . ']'
" Escapes, code spans, bracket constructs and braced blocks: a delimiter inside
" one neither closes a run nor counts as one between two letters.
let s:word_after = '[[:alnum:]'
      \ . '\u00aa\u00b5\u00ba\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u02c1\u02c6-\u02d1\u02e0-\u02e4\u02ec\u02ee'
      \ . '\u0370-\u0374\u0376-\u037d\u037f\u0386\u0388-\u03f5\u03f7-\u03ff\u0400-\u0481\u0483-\u052f'
      \ . '\u0591-\u05bd\u05bf\u05c1\u05c2\u05c4\u05c5\u05c7-\u05f2\u0610-\u061a\u0620-\u0669\u066e-\u06d3'
      \ . '\u06d5-\u06dc\u06df-\u06e8\u06ea-\u06fc\u06ff\u0900-\u0963\u0966-\u096f\u0971-\u09f1\u09f4-\u09f9'
      \ . '\u09fc\u09fe-\u0a75\u0a81-\u0aef\u0af9-\u0b6f\u0b71-\u0bf2\u0c00-\u0c6f\u0c78-\u0c7e\u0c80-\u0c83'
      \ . '\u0c85-\u0d4e\u0d54-\u0d78\u0d7a-\u0df3\u0e01-\u0e3a\u0e40-\u0e4e\u0e50-\u0e59\u0e81-\u0edf'
      \ . '\u1100-\u11ff\u1e00-\u1eff\u3041-\u309a\u309d-\u309f\u30a1-\u30fa\u30fc-\u30ff\u3400-\u4dbf'
      \ . '\u4e00-\u9fff\uac00-\ud7a3'
      \ . ']'
let s:held = '[!<\[\\\x60{]\@=\%(\\[^[:alnum:][:space:]]'
for s:n in [1, 2, 3]
  " A code span closes at a run of the same length.
  let s:tick = '\%x60\@1<!\%x60\{' . s:n . '}\%x60\@!'
  let s:code = '\%([^\x60\n]\|\%x60\@1<!\%(\%x60\{' . (s:n + 1) . ',}'
        \ . (s:n > 1 ? '\|\%x60\{1,' . (s:n - 1) . '}' : '') . '\)\%x60\@!\)*'
  let s:held .= '\|' . s:tick . s:code . s:tick
  if s:n == 1
    " One of a single backtick may cross the line break. It stands outside of
    " `\@>`, which matches no line break in the NFA engine.
    let s:held_break = s:tick . s:code . '\n' . s:code . s:tick
  endif
endfor
let s:held .= '\|!\=' . s:link_label . '\%((' . s:link_dest . s:link_title . ')\|\[[^][\n]*\]\|{\@=\)'
      \ . '\|\[\^[^]\n]\+\]\|[\^[:alnum:]]\@1<=\[[^][\n]*\]\|{[^{} \n][^{}\n]*}'
      \ . '\|' . s:url_autolink . '\|' . s:email_autolink . '\)'
unlet s:n s:tick s:code
function! s:emphasis(group, delim, extra_open, contains) abort
  let l:d = a:delim
  " `\%#=2` keeps these on the NFA engine: the backtracking fallback Vim uses on a
  " long line rejects the wide ranges in s:wordch (E945).
  " The first lookahead rejects unclosed openers. Its ASCII guard is a subset
  " of s:word_after, so the second lookahead still decides Unicode boundaries.
  " Scan plain text in runs and test links only at their sigils. Keep each
  " atom committed so a delimiter in a destination cannot be retried as text.
  let l:end = '\S\@1<=' . l:d . s:word_after . '\@!'
  let l:plain = '[^!<\[\\\x60{\n' . substitute(l:d, '\\', '', 'g') . ']\+'
  let l:atom = '\%(' . l:plain . '\|' . s:held . '\|[!<\[\\\x60{]'
        \ . '\|' . l:d . '\@=' . s:wordch . '\@1<!' . l:d . '\)\@>'
  let l:open = '\%#=2' . l:d . '\@=\%(' . s:wordch . '\|' . l:d . '\)\@1<!' . l:d . '\%(\s\|' . l:d . a:extra_open . '\)\@!'
        \ . '\%(\%([^\n]*\n\)\=[^\n]\{-}\%([^\\[:space:]]\|\\\\\)' . l:d . '[A-Za-z0-9]\@!\)\@='
        \ . '\%(\%(' . l:atom . '\)\{-}\%(\%(\n\|' . s:held_break . '\)\%(' . l:atom . '\)\{-}\)\{-,1}' . l:end . '\)\@='
  execute 'syntax region ' . a:group . ' matchgroup=carveDelim start=`' . l:open . '` end=`\%#=2' . l:end . '`'
        \ . ' skip=`' . s:held . '` keepend contains=' . a:contains . ' concealends nextgroup=carveElementAttr'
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
execute 'syntax match carveBoldItalic `/\*\s\@!\%(\%(' . s:opaque . '\|[^*]\)\@>\)\+\*/` contains=carveEscape nextgroup=carveElementAttr'

" Every table cell is inline content of its own (C2-B-223): a delimiter without
" a closer in front of the next pipe is text. Defined after the emphasis rules
" so it wins at the same column. Plain text is one step; a delimiter that has no
" closer within 200 steps is text as well, so that it cannot leave the cell.
for s:sigil in ['\*', '\/']
  let s:close = '\%(\S\@1<=' . s:sigil . '[[:alnum:]]\@!\)\@!'
  let s:part = substitute(s:cell_part, '\V[^`|\\\\]\\+',
        \ '\=''[^`|\\'' . s:sigil[1] . '']\+\|'' . s:sigil', '')
  execute 'syntax match carveTableText /\%#=1' . s:sigil
        \ . '\%(|\|' . s:part . '\%(\%(' . s:close . s:part . '\)\{,199}\)\@>'
        \ . s:close . '\%(|\|' . s:part . '\)\)\@=/ contained'
endfor
unlet s:sigil s:close s:part

" Superscript / subscript: braced forms only, {^text^} and {,text,}.
syntax match carveSuper /{\^[^{}]*\^}/ contains=carveEscape nextgroup=carveElementAttr
syntax match carveSub   /{,[^{}]*,}/   contains=carveEscape nextgroup=carveElementAttr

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
syntax match carveForcedItalic    ,{/[^{}]\+/}, contains=carveEscape nextgroup=carveElementAttr
syntax match carveForcedBold      /{\*[^{}]\+\*}/ contains=carveEscape nextgroup=carveElementAttr
syntax match carveForcedUnderline /{_[^{}]\+_}/   contains=carveEscape nextgroup=carveElementAttr
syntax match carveForcedStrike    /{\~[^{}]\+\~}/ contains=carveEscape nextgroup=carveElementAttr
syntax match carveForcedHighlight /{=[^{}]\+=}/   contains=carveEscape nextgroup=carveElementAttr

" Inline code (verbatim) and raw inline `code`{=html}.
" Behind a backtick only an escaped one lets a run start. The check is atomic, so
" it comes before a look at the next line.
let s:run_first = '\%(`\@1<!\|\%(\%(^\|[^\\]\)\\\%(\\\\\)*`\)\@20<=\)\@>'
execute 'syntax region carveCode matchgroup=carveDelim start=/\%#=1' . s:run_first . s:run_start . '/'
      \ . ' end=/' . s:run_end . '/ oneline keepend contains=@NoSpell nextgroup=carveElementAttr'
" A single-backtick span whose closer is on the next line. A list marker there
" starts an item, but outside a list it is text, which carveCodeLines covers.
" A table row takes neither, since its spans close on it.
" The count keeps a long line within 'maxmempattern'.
let s:run_other = '[^`\n]*\%(``\+`\@![^`\n]*\)\{,200}'
for [s:group, s:not_at] in [['carveCodeLines', ''], ['carveCodeNext', '\|' . s:marker_line]]
  execute 'syntax region ' . s:group . ' matchgroup=carveDelim start=/\%#=1' . s:run_first . '``\@!\%('
        \ . s:run_other . '\n\%(' . s:interrupt('[ \t]*') . s:not_at . '\)\@!' . s:run_other . '``\@!\)\@=/'
        \ . ' end=/`\@1<!``\@!/ keepend contains=@NoSpell nextgroup=carveElementAttr'
endfor
execute 'syntax match carveRawInline /\%#=1' . s:run_first . '\(`\+\)`\@!\%(' . s:run_close . '\)\@>{=[[:alnum:]_+-]\+}/ contains=@NoSpell'
unlet s:run s:run_close s:run_start s:run_end s:run_first s:run_other s:group s:not_at s:math_display

" Links, autolinks, images, cross-refs, references.
syntax region carveLink matchgroup=carveDelim start=/\[/ end=/\]/ oneline keepend
      \ nextgroup=carveLinkUrl,carveLinkRef contains=@carveInlineNoLink concealends
execute 'syntax match carveLinkUrl `(' . s:link_dest . s:link_title . ')` contained contains=carveUrl nextgroup=carveElementAttr'
syntax match carveLinkRef /\[[^]]*\]/ contained nextgroup=carveElementAttr
execute 'syntax match carveImage `!\[[^]]*\](' . s:link_dest . s:link_title . ')` contains=carveUrl nextgroup=carveElementAttr'
" An image has the same three forms as a link, and only the leading `!` and the
" rendered element differ. Without these two rules the `!` was left as prose and
" the rest was claimed by carveLink, so `![alt][ref]` was coloured as a
" reference LINK - the surface said something false about the document.
" The full form takes a non-empty label; the collapsed one takes `[]` and reuses
" the definition the label would have named.
syntax match carveReferenceImage /!\[[^]]*\]\[[^]]\+\]/ nextgroup=carveElementAttr
syntax match carveCollapsedImage /!\[[^]]*\]\[\]/ nextgroup=carveElementAttr
execute 'syntax match carveAutolink `' . s:url_autolink . '\|' . s:email_autolink . '` contains=carveUrl nextgroup=carveElementAttr'
syntax match carveCrossRef /<\/#[[:alnum:]_-]\+>/
syntax match carveUrl /\%(https\?\|ftp\|mailto\):[^ \t)>]\+/ contained

" Footnote references and inline footnotes.
syntax match carveFootRef /\[\^[^]]\+\]/ nextgroup=carveElementAttr
syntax match carveFootInline /\^\[[^]]*\]/ contains=@carveInlineNoLink nextgroup=carveElementAttr

" Attributes glued to an element (C2-I-028). Any other `{k=v}` in a line is text,
" so only the `nextgroup` of an element leads here.
execute 'syntax match carveElementAttr /' . s:attr_run . '/ contained'
      \ . ' contains=carveOpenerAttrValue,carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang'

" Spans: [text]{.class}. A footnote reference takes attributes as an element.
" With an invalid block it is text.
syntax match carveSpanText /\[\%([^]^][^]]*\)\=\]{\@=/ contains=@carveInlineNoLink nextgroup=carveSpanBadAttr
syntax match carveSpanBadAttr /{[#.:]\%(.*#}\)\@![^}]*}/ contained
execute 'syntax match carveSpan /\[\%([^]^][^]]*\)\=\]\ze\%({}\|' . s:attr_run . '\)/'
      \ . ' contains=carveSpanDelim nextgroup=carveElementAttr'
syntax match carveSpanDelim /[][]/ contained

" Inline attributes attached to a preceding element: {#id .class k=v}
" The language branch is spelled out rather than folded into the leading `[#.]`
" class, because the tag has a LENGTH limit: a subtag is at most eight
" characters, so `{:toolongtag}` is prose and not an attribute block at all.
" Braces with a key first and a cross-reference with a label are text, names in them too.
" In a table row they end at a pipe, so with one they are not read behind a pipe.
execute 'syntax match carveLiteralText /[{<]\@=\%([^|}>]*|\&\%(|.*\)\@<=\)\@!\%({\@=\%(}\||=\=\)\@2<!\%(^' . s:attr_run . '\s*$\)\@!' . s:attr_run
      \ . '\|<\/#[[:alnum:]_-]*[^[:alnum:]_> \t-][^> \t]*>\)/ transparent contains=NONE'
execute 'syntax match carveInlineAttr /{\@=\%({:[[:alnum:]-]\{-}[[:alnum:]]\{9}\)\@!\%({[#.:]\)\@=\%(' . s:attr_run . '\)\@=[^}]*}/'
      \ . ' contains=carveAttrId,carveAttrClass,carveAttrKey,carveAttrLang'

" Extension inline: :type[content]{attrs}. The name ends in a letter or digit,
" and no extension starts behind a letter, a digit or an unescaped colon, so
" `config:items[0]`, `std::vec[0]` and `:a-[x]` are text (C2-I-094, C2-I-129).
let s:ext_name = '\%([[:alpha:]]\|[[:alpha:]_][[:alnum:]_-]*[[:alnum:]]\)'
execute 'syntax match carveExtInline /\%([[:alnum:]]\|\%(^\|[^\\]\):\)\@<!:' . s:ext_name . '\[[^]]*\]/ nextgroup=carveElementAttr'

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
" It starts behind anything but a letter or a digit, and none may follow it.
for [s:group, s:sigil] in [['carveMention', '@'], ['carveTag', '#']]
  execute 'syntax match ' . s:group . ' /\%#=2' . s:sigil . '\%(' . s:wordch . s:sigil . '\)\@5<!'
        \ . '\%([[:alnum:]_-]*\a\)\@=\%([[:alnum:]_][[:alnum:]_-]*\)\@>' . s:word_after . '\@!/'
endfor
unlet s:group s:sigil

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
      \ /:\@1<=\%(@[[:alpha:]_][[:alnum:]_-]*:\)\@<=\%("\%(\\.\|[^"\\]\)*"\|'\%(\\.\|[^'\\]\)*'\|[^ \t}]\+\)/
      \ contained
syntax match carveIncludeOption
      \ /@[[:alpha:]_][[:alnum:]_-]*\%([ \t}@#]\@=\|:\%("\%(\\.\|[^"\\]\)*"\|'\%(\\.\|[^'\\]\)*'\|[^ \t}]*\)\)/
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
syntax match carveSymbol  /\%(^\|[[:blank:]([]\)\@1<=:[[:alnum:]+-][[:alnum:]_+-]*:/ nextgroup=carveElementAttr

" Smart typography. The arrow match owns its complete sign run (C2-I-115).
" A comparison is exact among < > = !, while adjacent hyphens are allowed
" (C2-I-117). The run boundaries keep a rejected long shaft as text.
syntax match carveTypography /\%#=1[<=-]\@=[<>=!-]\@1<!\%(<--->\|<-->\|<---\|<--\|--->\|-->\|<===>\|<==>\|<===\|<==\|===>\|==>\)\%([<>=!-]\)\@!/
syntax match carveTypography /\%#=1[!<>]\@=[<>=!]\@1<!\%(!=\|<=\|>=\)\%([<>=!]\)\@!/
syntax match carveTypography /{--}\|\.\.\.\|\%(+\)\@<!+-\%([+-]\)\@!\|(tm)/
" Hyphen runs are dashes only when they are not attached to an angle bracket.
syntax match carveTypography /-\@=[<-]\@1<!-\{2,}\%([->]\)\@!/

" CriticMarkup: {+ins+} {-del-} {#comment#}
syntax region carveCriticIns matchgroup=carveCriticDelim start=/{+/ end=/+}/ oneline keepend nextgroup=carveElementAttr
syntax region carveCriticDel matchgroup=carveCriticDelim start=/{-/ end=/-}/ oneline keepend nextgroup=carveElementAttr
syntax region carveCriticCom matchgroup=carveCriticDelim start=/{#/ end=/#}/ oneline keepend nextgroup=carveElementAttr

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
" behind a bare div run only after a space (`:::{.x}` is text). A quoted div
" opener carries them too.
execute 'syntax match carveOpenerAttr contained /\%(\%(' . s:code_head . '\)\|\%(' . s:div_head . '\)\)\@<='
      \ . s:attr_run . '\ze[ \t]*$/'
      \ . ' contains=carveOpenerAttrValue,carveAttrId,carveAttrClass,carveAttrKey,carveOpenerAttrLang'
" A value is opaque: `{href=/a#top}` holds no id.
" A language tag has no length limit here (C2-I-030).
syntax match carveOpenerAttrLang /\%({\| \)\@<=:\%([[:alnum:]]\+\%(-[[:alnum:]]\+\)*\)\=\%([ }]\)\@=/ contained
execute 'syntax match carveOpenerAttrValue /=\@<=' . s:attr_value . '/ contained'
unlet! s:attr_value s:attr_part s:title s:label s:tail s:code_head s:div_head

" Inline cluster (note: no link inside link to avoid recursion).
syntax cluster carveInlineNoLink contains=carveLiteralText,carveInclude,carveSnippetUse,carveItalic,carveBold,carveBoldItalic,carveSuper,carveSub,carveCode,carveLiteralInline,carveEscape,carveHardBreak,carveMention,carveTag,carveSymbol,carveTypography,carveForcedItalic,carveForcedBold,carveForcedUnderline,carveForcedStrike,carveForcedHighlight,carveAutolink,carveCrossRef,carveFootRef,carveMathInline,carveCitation,carveCallout
syntax cluster carveInline contains=@carveInlineRow,carveCodeLines,carveCodeNext
syntax cluster carveInlineRow contains=@carveInlineNoLink,carveCommentInline,carveLink,carveImage,carveReferenceImage,carveCollapsedImage,carveSpanText,carveSpan,carveFootInline,carveRawInline,carveExtInline,carveInlineAttr,carveCriticIns,carveCriticDel,carveCriticSub,carveCriticCom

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
execute 'syntax match carveBehindLeafExt /' . s:leaf_ext . '/ contained contains=carveLeafExtName,carveInlineAttr'
execute 'syntax match carveLeafExtName /::\zs' . s:ext_name . '\ze\[/ contained'
" An include that stands alone on its line is a block (C2-B-201 to C2-B-204).
let s:include_path = '\%("\%(\\.\|[^"\\]\)\+"\|\%u201c[^\u201d]\+\%u201d\|[^ \t#@}"\u201c]\+\)'
let s:include_value = '\%("\%(\\.\|[^"\\]\)*"\|''\%(\\.\|[^''\\]\)*''\|[^@} \t"''][^@} \t]*\)'
let s:include_options = '\%( *@\h[[:alnum:]_-]*\%(:' . s:include_value . '\)\=\)*'
let s:include = '{{ \+' . s:include_path . s:include_options . '\%( *#\w[[:alnum:]_-]*\)\=' . s:include_options . ' \+}}'
let s:para_skip = '\%(' . s:interrupt('') . '\|' . s:opener('') . '\|' . s:marker_line
      \ . '\|\^ \+\S\|: \+\S\|+' . s:row_cells . '\s*$\|!\[\|\$\$`[^`]\+`\%({[^}]*}\)\=\s*$\|' . s:snippet_def . '\|' . s:leaf_ext
      \ . '\|{{ \+\$[A-Za-z0-9_][A-Za-z0-9_-]* \+}}\s*$\|' . s:include . '\s*$\|' . s:attr_run . '\s*$\)'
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
        \ . ' transparent contains=TOP,carveParagraph,carveSnippetDef,carveCodeLines,' . join(map(range(0, s:n), '"carveListItem" . v:val'), ',')
  " A list owns indented fences inside a figure. Its unindented boundary
  " returns control to the enclosing div, just as for an ordinary item.
  execute 'syntax region carveFigureItem' . s:n . ' contained transparent keepend'
        \ . ' containedin=carveFigureGroup,carveNestedDiv'
        \ . ' start=/^\ze' . s:in . s:marker . ' \+\S/'
        \ . ' end=/^\ze \{0,' . s:n . '}\%(:\{3,}\|`\{3,}\)/'
        \ . ' end=/^\s*\n\ze \{0,' . s:n . '}\S/'
        \ . ' contains=TOP,carveFigureGroup,carveParagraph,carveSnippetDef,carveCodeLines,@carveListItems'
endfor

" Indented blocks that only open inside a list item: at the top level an
" indented `# H` is prose.
execute 'syntax match carveListHeading /\%#=1^\%([ \t]\+[#=]\)\@=' . s:not_text . '[ \t]\+\%(#\{1,6}\|=\{1,6}\) \+\S.*$/ contained containedin=carveListDefRest,' . s:item_names
      \ . ' contains=@carveInline,carveTrailingComment,@Spell'
execute 'syntax match carveListDefTerm /\%#=1^\%([ \t]\+:\)\@=' . s:not_text . '[ \t]\+:: \+\S.*$/ contained containedin=' . s:item_names . ',carveListDefRest'
      \ . ' contains=@carveInline,@Spell nextgroup=carveListDefTerm,carveListDefRest skipnl skipempty'
execute 'syntax match carveListDefBody /^[ \t]\+: \+\S.*$/ contained containedin=' . s:item_names . ' contains=@carveInline,@Spell'
" The rest of a list from its first description on. Each term leads to the next.
syntax match carveListDefTerm /^[ \t]\+:: \+\S.*$/ contained contains=@carveInline,@Spell
      \ nextgroup=carveListDefTerm,carveListDefRest skipnl skipempty
syntax region carveListDefRest contained transparent start=/^\z(\s\+\)\ze: \+\S/
      \ end=/^\ze\z1:: \+\S/ end=/^\ze\z1\%(: \)\@!\S/ end=/^\ze\z1\@!\s*\S/
      \ contains=TOP,carveParagraph,carveSnippetDef,carveCodeLines nextgroup=carveListDefTerm
syntax match carveListDefBody /^[ \t]\+: \+\S.*$/ contained containedin=carveListDefRest contains=carveDefMarker,@carveInline,@Spell
" The same in a quote, where every line has its own prefix.
execute 'syntax region carveQuotedDefList transparent start=/\%#=1^\%([ \t]*>\)\@=\%(^[ \t]*\%(' . s:fence_lead . '*> \)\+' . s:fence_lead . '*' . s:text . '.*\n\)\@<!'
      \ . '\ze\z([ \t]*>\%( >\)*\) :: \+\S/ end=/^\ze\%(\z1\%( \|$\)\|\s*\^ \)\@!/ end=/^\ze\z1 \%(::\= \)\@!\S/ contains=TOP'
syntax match carveQuotedDefLine /^[ \t]*>\%( >\)* ::\= \+\S.*$/ contained containedin=carveQuotedDefList
      \ contains=carveQuotePrefix,carveQuotedDefMarker,carveQuotedDefTerm,@carveInline,carveTrailingComment,@Spell nextgroup=carveCaption skipnl
syntax match carveQuotedDefMarker /\%(^[ \t]*>\%( >\)* \)\@<=: \@=/ contained nextgroup=@carveBehindMarker skipwhite
unlet s:not_text s:item_text s:quoted_open s:quoted_block

" An image or display math line takes a caption.
execute 'syntax match carveFigureLine /^[ \t]*\%(!' . s:link_label . '\%((' . s:link_dest . s:link_title . ')\|\[[^]]*\]\)\%({[^}]*}\)\=\|\$\$`[^`]\+`\)\s*$/'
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
syntax match carveRefDef   /^\[[^^][^]]*\]: .*$/ contains=carveRefLabel,carveUrl
syntax match carveFootDef  /^\[\^[^]]\+\]: .*$/  contains=carveFootRef,carveFootDefMarker,@carveInline
syntax match carveFootDefMarker /\%(^\[\^[^]]\+\]\)\@<=:\ze / contained transparent contains=NONE nextgroup=@carveBehindMarker skipwhite
syntax match carveAbbrDef  /^\*\[[^]]\+\]: .*$/  contains=carveAbbrLabel

" Thematic break: three or more stars. `---`, `___` and spaced runs are text
" in Carve 0.2 (U-044, U-045).
syntax match carveRule /^\s*\*\{3,}\s*$/

let b:carve_fence_lead = s:fence_lead
let b:carve_text_above = '\%(^[ \t]*' . s:fence_lead . '*' . s:text . '.*\n\)\@<!'
" A quote that is one or two levels deeper than text in the quote above is text too.
for s:n in [1, 2]
  let b:carve_text_above .= '\%(\%(^[ \t]*\%(> *\)\{' . s:n . '}' . s:fence_lead . '*' . s:text . '.*\n\)\@<=[ \t]*\%(> *\)\{' . (s:n + 1) . '}\)\@!'
endfor
execute 'source ' . fnameescape(expand('<sfile>:p:h') . '/carve-fences.vim')
unlet b:carve_fence_lead b:carve_text_above
" A quote marker deeper than the text above is text. Defined after the general rule.
for s:n in range(1, 4)
  execute 'syntax match carveQuotePrefix contained /^\%(\%([ \t]*>\%( \|$\)\)\{' . (s:n + 1) . '}\)\@=\%(^[ \t]*\%(> \)\{' . s:n . '}' . s:fence_lead . '*' . s:text
        \ . '.*\n\)\@<=\%([ \t]*>\%( \|$\)\)\{' . s:n . '}/'
endfor
unlet s:n s:text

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
highlight default link carveHeadingMore Title

highlight default link carveComment       Comment
highlight default link carveTrailingComment Comment
highlight default link carveCommentInline  Comment
highlight default link carveCommentDelim   Comment
highlight default link carveCommentBlock   Comment
highlight default link carveListCommentBlock carveCommentBlock
highlight default link carveBehindComment  carveCommentBlock
highlight default link carveCommentFence   Comment
highlight default link carveTodo           Todo

highlight default link carveFrontmatter      PreProc
highlight default link carveFrontmatterFence Delimiter

highlight default link carveRule           Statement
highlight default link carveBlockquote     Normal
highlight default link carveQuoteBelowHeading carveBlockquote
highlight default link carveQuotedDefLine  carveBlockquote
highlight default link carveQuotePrefix    Delimiter
highlight default link carveQuotedHeading    carveHeading1
highlight default link carveQuotedListMarker carveListBullet
highlight default link carveQuotedTaskMark   carveTaskMark
highlight default link carveQuotedDefTerm    carveDefTerm
highlight default link carveQuotedDivFence   carveDivFence
highlight default link carveQuotedRule      carveRule
highlight default link carveQuotedTable      carveTable
highlight default link carveQuotedCodeBlock  carveCodeBlock
highlight default link carveCaption        Special
highlight default link carveListCaption    carveCaption

highlight default link carveListBullet     Statement
highlight default link carveListNumber     Statement
highlight default link carveListTask       Statement
highlight default link carveTaskMark       Special
highlight default link carveBehindListBullet  carveListBullet
highlight default link carveBehindListNumber  carveListNumber
highlight default link carveBehindListTask    carveListTask
highlight default link carveBehindHeading     carveHeading1
highlight default link carveBehindDefTerm     carveDefTerm
highlight default link carveBehindQuotePrefix carveQuotePrefix
highlight default link carveBehindTable       carveTable
highlight default link carveBehindDivFence    carveDivFence
highlight default link carveBehindRule        carveRule
highlight default link carveBehindAttr        carveBlockAttr
highlight default link carveBehindQuotedComment carveCommentBlock
highlight default link carveBehindQuotedCode  carveCodeBlock
highlight default link carveQuotedComment     carveCommentBlock
highlight default link carveDefTerm        Type
highlight default link carveDefBody        Normal
highlight default link carveDefMarker      Delimiter
highlight default link carveListHeading    carveHeading1
highlight default link carveListDefTerm    carveDefTerm
highlight default link carveQuotedDefMarker carveDefMarker
highlight default link carveListDefBody    carveDefBody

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
highlight default link carveListMathDisplay carveMathDisplay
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
highlight default link carveTableComment   Comment
highlight default link carveTableContinuation Normal
highlight default link carveTableRowContinuation carveTableContinuation
highlight default link carveTableContinuationMarker Delimiter
highlight default link carveTableSpan      Special

highlight default link carveRefDef         Identifier
highlight default link carveFootDef        Identifier
highlight default link carveAbbrDef        Identifier
highlight default link carveRefLabel       Identifier
highlight default link carveAbbrLabel      Identifier

highlight default link carveBlockAttr      PreProc
highlight default link carveInlineAttr     PreProc
highlight default link carveElementAttr    PreProc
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
highlight default link carveCodeLines      carveCode
highlight default link carveCodeNext       carveCode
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
highlight default link carveSpanDelim      Delimiter
highlight default link carveExtInline      Function
highlight default link carveLeafExt         Delimiter
highlight default link carveBehindLeafExt   carveLeafExt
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

" Many color schemes define no Italic, and `:colorscheme` clears it.
highlight default Italic term=italic cterm=italic gui=italic
augroup carveItalicGroup
  autocmd!
  autocmd ColorScheme * highlight default Italic term=italic cterm=italic gui=italic
augroup END


syntax region carveLineVerbatim matchgroup=carveDelim
      \ start=/\%(\$\{1,2}\|!\)\?\z(`\+\)\%(`\)\@!/
      \ end=/\%(`\)\@<!\z1\%(`\)\@!\|$/ contained keepend contains=@NoSpell nextgroup=carveElementAttr
highlight default link carveLineVerbatim String

" Defined last, because carveRule claims the same three dashes. Without a
" closer the frontmatter runs to the end of the buffer (carve#5016).
syntax region carveFrontmatter matchgroup=carveFrontmatterFence
      \ start=/\%^---\%( \=[[:alnum:]]\+\)\=[ \t]*$/ end=/^---[ \t]*$/ keepend contains=@NoSpell
      \ nextgroup=carveHeading1,carveHeading2,carveHeading3,carveHeading4,carveHeading5,carveHeading6 skipnl

" A metadata block further down needs a format name, column 0, and a blank or an
" attribute line above it.
syntax region carveFrontmatter matchgroup=carveFrontmatterFence
      \ start=/\%(^[ \t]*\%({[^}]*}[ \t]*\)\=\n\)\@<=--- \=[[:alnum:]]\+[ \t]*$/ end=/^---[ \t]*$/ keepend contains=@NoSpell
      \ nextgroup=carveHeading1,carveHeading2,carveHeading3,carveHeading4,carveHeading5,carveHeading6 skipnl

let b:current_syntax = 'carve'

let &cpo = s:save_cpo
unlet s:save_cpo
