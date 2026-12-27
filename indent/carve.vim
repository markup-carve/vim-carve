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
  " Markers: `-`, `*`, `1.`, `1)`, `a.`, `iv)`, a bare `.`, each with an
  " optional glued attribute block (`-{.c} item`). `+` is not a bullet, and
  " a letter or roman marker with a dot needs two spaces (`a.  item`).
  let marker = matchstr(prev, '^\s*\%(\%([-*]\|\d\+[.)]\|\%(\a\|[ivxlcdmIVXLCDM]\+\))\|\.\)\%({[^}]*}\)\= \+\|\%(\a\|[ivxlcdmIVXLCDM]\+\)\.\%({[^}]*}\)\=  \+\)\ze\S')
  if marker !=# ''
    " Width of the leading whitespace plus the marker plus following spaces.
    return strdisplaywidth(marker)
  endif

  return prev_indent
endfunction
