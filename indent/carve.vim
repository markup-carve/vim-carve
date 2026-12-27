" Carve indent file
" Part of markup-carve/vim-carve
" Minimal indent: a new line continues the list item or quote above it.
if exists('b:did_indent')
  finish
endif
let b:did_indent = 1

setlocal indentexpr=GetCarveIndent()
setlocal indentkeys=!^F,o,O
setlocal autoindent
" Vim rewrites the leading whitespace even of a line that keeps its indent. A
" tab in place of spaces breaks YAML frontmatter and changes code.
setlocal preserveindent

let b:undo_indent = 'setlocal indentexpr< indentkeys< autoindent< preserveindent<'

if exists('*GetCarveIndent')
  finish
endif

" The list markers of syntax/carve.vim, with the leading whitespace and the
" required spaces.
let s:lower = '\%(\l\|\%(\l\{2,9}[.)]\)\@=m\{0,3}\%(cm\|cd\|d\=c\{0,3}\)\%(xc\|xl\|l\=x\{0,3}\)\%(ix\|iv\|v\=i\{0,3}\)\)'
let s:upper = '\%(\u\|\%(\u\{2,9}[.)]\)\@=M\{0,3}\%(CM\|CD\|D\=C\{0,3}\)\%(XC\|XL\|L\=X\{0,3}\)\%(IX\|IV\|V\=I\{0,3}\)\)'
let s:marker_attr = '\%({ *\%([#.:]\|[[:alpha:]_][[:alnum:]_-]*=\|\a[[:alnum:]_-]*[ }]\@=\)[^}]*}\)\='
let s:marker_one = '\%([-*]\|\%(\d\{1,9}\|' . s:lower . '\)[.)]\|' . s:upper . ')\|\.\)' . s:marker_attr
let s:marker_two = s:upper . '\.' . s:marker_attr
let s:item = '^\s*\%(' . s:marker_one . ' \+\|' . s:marker_two . '  \+\)\ze\S'

function! GetCarveIndent() abort
  " Indentation is structure in lists, code and metadata, so `=` keeps the
  " indent of a line that has text. Only inserted lines get a computed one.
  if mode() !~# '^[iR]' && getline(v:lnum) =~# '\S'
    return -1
  endif

  let lnum = prevnonblank(v:lnum - 1)
  if lnum == 0
    return 0
  endif

  let prev = getline(lnum)
  let prev_indent = indent(lnum)

  " Continue a blockquote. The marker takes a space, or stands alone on its
  " line - `>no space` is a paragraph, so it must not hold the quote indent
  " (markup-carve/carve#525, same rule as syntax/carve.vim).
  if prev =~# '^[ \t]*>\( \|$\)'
    return prev_indent
  endif

  " A spaced thematic break (`- - -`, `* * *`) is not a list item.
  if prev =~# '^\s*\%(-\%( -\)\{2,}\|\*\%( \*\)\{2,}\)\s*$'
    return prev_indent
  endif

  " Continue inside a list item: align the body under the marker text.
  let marker = matchstr(prev, s:item)
  if marker !=# ''
    " Width of the leading whitespace plus the marker plus following spaces.
    return strdisplaywidth(marker)
  endif

  return prev_indent
endfunction
