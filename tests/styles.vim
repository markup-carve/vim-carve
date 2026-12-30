" Every Carve group has a visible style, and the constructs below get theirs.
" Run with vim -Nu NONE --cmd 'set rtp^=.' -es -S tests/styles.vim
set encoding=utf-8
syntax on
setlocal syntax=carve

" Groups that are plain on purpose.
let s:plain = {
      \ 'carveBlockquote': 'quoted text reads as text, its marker is carveQuotePrefix',
      \ 'carveDefBody': 'a definition reads as text, its marker is carveDefMarker',
      \ 'carveListDefBody': 'as carveDefBody',
      \ 'carveSpan': 'the text of a span, its brackets are carveSpanDelim',
      \ 'carveTable': 'cell text, the pipes are carveTableSep',
      \ 'carveTableBelowRow': 'as carveTable',
      \ 'carveTableBelowHead': 'as carveTable',
      \ 'carveTableFirst0': 'as carveTable',
      \ 'carveTableCounted': 'as carveTable',
      \ 'carveTableRowContinuation': 'as carveTable',
      \ 'carveLazyQuote': 'a quote marker that is text',
      \ 'carveSpanText': 'brackets with an invalid attribute block are text',
      \ 'carveSpanBadAttr': 'as carveSpanText',
      \ 'carveBehindTable': 'as carveTable',
      \ 'carveQuotedTable': 'as carveTable',
      \ 'carveTableContinuation': 'as carveTable',
      \ 'carveTableHeadContinuation': 'as carveTable',
      \ 'carveTableText': 'an unclosed delimiter in a cell',
      \ 'carveInclude': 'the padding between the parts of a directive',
      \ 'carveFigureGroup': 'holds other blocks',
      \ 'carveCrossRefOld': 'transparent',
      \ 'carveParagraph': 'transparent',
      \ 'carveDefList': 'transparent',
      \ 'carveNestedDiv': 'transparent',
      \ 'carveFigureLine': 'transparent',
      \ 'carveLineBlockBody': 'transparent',
      \ }
let s:plain_pattern = '^carve\%(ListItem\|FigureItem\)\d\+$\|^carveCodeB\%(ody\|lock_\)'

function! s:visible(group) abort
  let id = synIDtrans(hlID(a:group))
  for mode in ['cterm', 'gui']
    for what in ['fg', 'bg', 'bold', 'italic', 'underline', 'reverse', 'strike']
      if synIDattr(id, what, mode) !~# '^\%(\|0\|-1\)$'
        return 1
      endif
    endfor
  endfor
  return 0
endfunction

let s:defined = {}
for s:line in split(execute('syntax list'), "\n")
  let s:name = matchstr(s:line, '^carve\w\+')
  if !empty(s:name) && s:line !~# '\scluster='
    let s:defined[s:name] = 1
  endif
  for s:name in split(s:line, 'matchgroup=\zecarve')[1:]
    let s:defined[matchstr(s:name, '^\w\+')] = 1
  endfor
endfor
call assert_true(len(s:defined) > 100, 'syntax list gave ' . len(s:defined) . ' groups')
for s:group in keys(s:defined)
  let s:is_plain = has_key(s:plain, s:group) || s:group =~# s:plain_pattern
  if !s:is_plain
    call assert_true(s:visible(s:group), s:group . ' has no visible style')
  endif
endfor
for s:group in keys(s:plain)
  call assert_true(has_key(s:defined, s:group), s:group . ' is listed as plain but not defined')
  call assert_false(s:visible(s:group), s:group . ' is listed as plain but has a style')
endfor
for s:group in getcompletion('carve', 'highlight')
  if !empty(synIDattr(hlID(s:group), 'name')) && execute('highlight ' . s:group) =~# 'links to'
    call assert_true(has_key(s:defined, s:group), s:group . ' has a link but no syntax rule')
  endif
endfor

" A color scheme clears groups it does not define.
for s:scheme in ['', 'default', 'desert', 'peachpuff']
  if !empty(s:scheme)
    execute 'colorscheme ' . s:scheme
  endif
  for s:group in ['carveItalic', 'carveForcedItalic']
    call assert_true(s:visible(s:group), s:group . ' is plain in color scheme "' . s:scheme . '"')
  endfor
endfor
highlight clear

" [lines, line, text, group]: every non-blank character of the first `text` in
" that line must have the group; '' stands for no visible style.
let s:cases = [
      \ [['> a'], 1, '>', 'carveQuotePrefix'],
      \ [['> > a'], 1, '> >', 'carveQuotePrefix'],
      \ [['> a'], 1, 'a', ''],
      \ [['>a'], 1, '>a', ''],
      \ [['> a', '> > b'], 2, '> b', ''],
      \ [['> - a', '> > b'], 2, '> b', ''],
      \ [['> > a', '> > b'], 2, '> >', 'carveQuotePrefix'],
      \ [['> = a', '> > b'], 2, '> >', 'carveQuotePrefix'],
      \ [['> a', '> - b'], 2, '- b', ''],
      \ [['> - a', '> - b'], 2, '-', 'carveQuotedListMarker'],
      \ [['> a', '> = b'], 2, '= b', ''],
      \ [['> - a', '> :: b'], 2, ':: b', ''],
      \ [['- a', '> b'], 2, '> b', ''],
      \ [['- a', '', '> b'], 3, '>', 'carveQuotePrefix'],
      \ [['- = a', '> b'], 2, '>', 'carveQuotePrefix'],
      \ [['- a', '  = b'], 2, '= b', ''],
      \ [['- a', '', '  = b'], 3, '= b', 'carveListHeading'],
      \ [['- a', '  :: b'], 2, ':: b', ''],
      \ [['- a', '', '  : b'], 3, ': b', ''],
      \ [['- :: a', '  : b', '  :: c'], 2, ':', 'carveDefMarker'],
      \ [['- :: a', '  : b', '  :: c'], 3, ':: c', 'carveListDefTerm'],
      \ [['.  . a'], 1, '.  .', ''],
      \ [['> ***'], 1, '***', 'carveQuotedRule'],
      \ [['> - [x] a'], 1, '[x]', 'carveQuotedTaskMark'],
      \ [['> - [x]'], 1, '-', 'carveQuotedListMarker'],
      \ [[':: T', ': D'], 2, ':', 'carveDefMarker'],
      \ [[':: T', ': D'], 2, 'D', ''],
      \ [['| a |', '+ b |'], 2, '+', 'carveTableContinuationMarker'],
      \ [['| a |', '+ b |'], 2, 'b', ''],
      \ [['[a]{kbd} x'], 1, '[', 'carveSpanDelim'],
      \ [['[a]{kbd} x'], 1, ']', 'carveSpanDelim'],
      \ [['[a]{kbd} x'], 1, '{kbd}', 'carveElementAttr'],
      \ [['[a]{1} x'], 1, '[a]{1}', ''],
      \ [['[a]{#b%} x'], 1, '[a]{#b%}', ''],
      \ [['[a]{k=} x'], 1, '[a]{k=}', ''],
      \ [['[a]{=x=}'], 1, '{=x=}', 'carveForcedHighlight'],
      \ [['*a*{k=v} x'], 1, 'k=', 'carveAttrKey'],
      \ [['*a*{k=v} x'], 1, 'v', 'carveOpenerAttrValue'],
      \ [['*a*{k=v} x'], 1, 'x', ''],
      \ [['*a*{k="}"} x'], 1, '"}"', 'carveOpenerAttrValue'],
      \ [['= H `a`{k=v}'], 1, 'k=', 'carveAttrKey'],
      \ [['> `a`{k=v}'], 1, 'k=', 'carveAttrKey'],
      \ [['*a*{1=2}'], 1, '{1=2}', ''],
      \ [['x {k=v} y'], 1, '{k=v}', ''],
      \ [['x{k=v} y'], 1, '{k=v}', ''],
      \ [['@user{k=v}'], 1, '{k=v}', ''],
      \ [['| a | < |'], 1, '<', 'carveTableColSpan'],
      \ [['| < | a |'], 1, '<', ''],
      \ [['| a | b |', '| ^ | < |'], 2, '<', ''],
      \ [['| a |', '| ^ |'], 2, '^', 'carveTableRowSpan'],
      \ [['| a |', '|{.c} ^ |'], 2, '^', 'carveTableRowSpan'],
      \ [['| a |', '| ^ x |'], 2, '^', ''],
      \ [['| ^ | a |'], 1, '^', ''],
      \ [['|= a |', '| ^ |'], 2, '^', ''],
      \ [['|= a |', '| ^ |', '| ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['|= a |', '|= ^ |'], 2, '^', 'carveTableRowSpan'],
      \ [['|= a | %% c', '| ^ |'], 2, '^', ''],
      \ [['|= a |= b | %% c', '| ^ |= d |'], 2, '^', 'carveTableRowSpan'],
      \ [['|= a |= b |', '| ^ |= d |', '| ^ | e |'], 3, '^', ''],
      \ [['|= a |= b |', '| ^ | d |'], 2, '^', ''],
      \ [['{header-rows=0}', '|= a |', '| ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['{.c header-rows="0"}', '{#i}', '|= a |', '+ b |', '| ^ |'], 5, '^', 'carveTableRowSpan'],
      \ [['{header-rows=0}', '|= ^ |'], 2, '^', ''],
      \ [['{header-rows=1}', '| a |', '| ^ |'], 3, '^', ''],
      \ [['{footer-rows=1}', '| a |', '+ b |', '| ^ |'], 4, '^', ''],
      \ [['+ a |'], 1, '+', ''],
      \ [['- - %%%', '    a', '  - *b*'], 3, 'b', 'carveBold'],
      \ [['= a', '  b', '> c', '^ d'], 3, '>', 'carveQuotePrefix'],
      \ [['= a', '  b', '> c', '^ d'], 4, 'd', 'carveCaption'],
      \ [['- a', '  b', '  > c'], 3, '> c', ''],
      \ [['- :: a', '  : b', '    c', '  :: d'], 4, ':: d', 'carveListDefTerm'],
      \ [['{header-rows=0}', '{footer-rows=1}', '|= a |', '| ^ |'], 4, '^', ''],
      \ [['{title="show header-rows=0 here"}', '|= a |', '| ^ |'], 3, '^', ''],
      \ [['{title="see footer-rows=1"}', '| a |', '| ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['{header-rows=''0''}', '| a |', '| ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['| a |', '+ b |', '+ c |'], 3, '+', 'carveTableContinuationMarker'],
      \ [['| a | < |', '| ^ | b |'], 2, '^', ''],
      \ [['|= a |', '|= b \|', '^ c'], 3, '^ c', ''],
      \ [['|= a |', '+ b |', '| ^ |'], 3, '^', ''],
      \ [['|= a |', '+ b |', '|= ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['| a |', '+ b |', '| ^ |'], 3, '^', 'carveTableRowSpan'],
      \ [['| a \| < |'], 1, '<', ''],
      \ [['| a \\| < |'], 1, '<', 'carveTableColSpan'],
      \ [['| a |', '| b \| ^ |'], 2, '^', ''],
      \ [['- | < | a |'], 1, '<', ''],
      \ [['- | a | < |'], 1, '<', 'carveTableColSpan'],
      \ [['| a |', '', '| ^ |'], 3, '^', ''],
      \ [['| a |', '+ ^ | < |'], 2, '^', ''],
      \ [['(@user) x'], 1, '@user', 'carveMention'],
      \ [['"#tag"'], 1, '#tag', 'carveTag'],
      \ [['a@user b#tag'], 1, 'a@user b#tag', ''],
      \ [["\u6f22@user"], 1, '@user', ''],
      \ [['\@user'], 1, 'user', ''],
      \ [['</#a|text>'], 1, '</#a|text>', ''],
      \ [['</#a|@user>'], 1, '</#a|@user>', ''],
      \ [['</#a|*b*> c'], 1, '</#a|*b*>', ''],
      \ [['</#a|`b`>'], 1, '</#a|`b`>', ''],
      \ [['[</#a|b>](u)'], 1, '#a|b', 'carveLink'],
      \ [['^[</#a|b>]'], 1, '#a|b', 'carveFootInline'],
      \ [['</#a> b'], 1, '</#a>', 'carveCrossRef'],
      \ [['</#a|see @user>'], 1, '@user', 'carveMention'],
      \ [['| </#a|text> |'], 1, 'text>', ''],
      \ [['{{ a.crv @code@k:v }}'], 1, '@code', 'carveIncludeOptionName'],
      \ [['{{ a.crv @code#a }}'], 1, '@code', 'carveIncludeOptionName'],
      \ [['{{ a.crv @code }}'], 1, '@code', 'carveIncludeOptionName'],
      \ [['{{ a.crv @code @k:v }}'], 1, '@code', 'carveIncludeOptionName'],
      \ [['* - a'], 1, '-', 'carveBehindListBullet'],
      \ [['- 1. a'], 1, '1.', 'carveBehindListNumber'],
      \ [['- - - a'], 1, 'a', ''],
      \ [['1. a. b'], 1, 'a.', 'carveBehindListNumber'],
      \ [['- = H'], 1, '= H', 'carveBehindHeading'],
      \ [['- [x] ## H'], 1, '## H', 'carveBehindHeading'],
      \ [['- - = H'], 1, '= H', 'carveBehindHeading'],
      \ [['- > = H'], 1, '= H', 'carveBehindHeading'],
      \ [['> - = H'], 1, '= H', 'carveBehindHeading'],
      \ [['- > a'], 1, '>', 'carveBehindQuotePrefix'],
      \ [['- >a'], 1, '>a', ''],
      \ [['- | a |'], 1, '|', 'carveTableSep'],
      \ [['- | a |', '  | ^ |'], 2, '^', 'carveTableRowSpan'],
      \ [['- | a'], 1, '| a', ''],
      \ [['- ::: note'], 1, ':::', 'carveBehindDivFence'],
      \ [['- ::: note'], 1, 'note', 'carveAdmonition'],
      \ [['- :: T'], 1, ':: T', 'carveBehindDefTerm'],
      \ [['- ***'], 1, '***', 'carveBehindRule'],
      \ [['- *** x'], 1, '*** x', ''],
      \ [['- + a'], 1, '+ a', ''],
      \ [['- : a'], 1, ': a', ''],
      \ [['text', '- = H'], 2, '- = H', ''],
      \ [['- :: T %% *c*'], 1, '%% *c*', 'carveTrailingComment'],
      \ [[':: T %% *c*'], 1, '%% *c*', 'carveTrailingComment'],
      \ [['> :: T %% *c*'], 1, '%% *c*', 'carveTrailingComment'],
      \ [['- ::: note %% *c*'], 1, '%% *c*', 'carveTrailingComment'],
      \ [['- ::: note {#id .c}'], 1, '#id', 'carveAttrId'],
      \ [['- [x] > ::: note {#id .c}'], 1, '.c', 'carveAttrClass'],
      \ [['> A.  [x] = H'], 1, '[x]', 'carveQuotedTaskMark'],
      \ [['> A.  [x] = H'], 1, '= H', 'carveBehindHeading'],
      \ [['- ::x[a]{.c}'], 1, '::', 'carveBehindLeafExt'],
      \ [['- [x] ::y[a]'], 1, 'y', 'carveLeafExtName'],
      \ [['> - ::x[a]'], 1, '[a]', 'carveBehindLeafExt'],
      \ [['- ::x[a] b'], 1, '::x', ''],
      \ [['- %%% x', '  *a*', '', '  %%%', '  *b*'], 1, '%%%', 'carveCommentFence'],
      \ [['- %%% x', '  *a*', '', '  %%%', '  *b*'], 2, '*a*', 'carveBehindComment'],
      \ [['- %%% x', '  *a*', '', '  %%%', '  *b*'], 5, 'b', 'carveBold'],
      \ [['- [x] %%%', '  *a*', '- *b*'], 2, '*a*', 'carveBehindComment'],
      \ [['- [x] %%%', '  *a*', '- *b*'], 3, 'b', 'carveBold'],
      \ [['- - %%%', '    *a*', '', '*b*'], 4, 'b', 'carveBold'],
      \ [['- %% c'], 1, '%% c', 'carveComment'],
      \ [['> - %% c'], 1, '%% c', 'carveTrailingComment'],
      \ [['- :smile: a'], 1, ':smile:', 'carveSymbol'],
      \ ]
" An element of each kind takes attributes, and these three take none.
for s:element in ['[a](b)', '[a][b]', '[a][]', '![a](b)', '![a][b]', '![a][]', '*a*', '/a/', '/*a*/', '`a`', '$`a`', '$$`a`',
      \ '!`a`', '<https://a.b>', '<a@b.c>', ':x[a]', ':a:', '^[a]', '[^a]', '{^a^}', '{,a,}', '{/a/}', '{*a*}', '{_a_}',
      \ '{~a~}', '{=a=}', '{+a+}', '{-a-}', '{#a#}', '{*a*}{.b}']
  call add(s:cases, [['x ' . s:element . '{key=7}'], 1, 'key=', 'carveAttrKey'])
endfor
for s:element in ['</#a>', '`a`{=html}', '{{ a.crv }}']
  call add(s:cases, [['x ' . s:element . '{key=7}'], 1, '{key=7}', ''])
endfor

for s:case in s:cases
  let [s:lines, s:lnum, s:text, s:want] = s:case[:3]
  silent %delete _
  call setline(1, s:lines + ['', 'end'])
  syntax sync fromstart
  " synID() reuses the state of the last line it was asked about.
  call synID(line('$'), 1, 1)
  let s:start = stridx(s:lines[s:lnum - 1], s:text)
  call assert_true(s:start >= 0, string(s:case))
  for s:i in range(strlen(s:text))
    if s:text[s:i] =~# '\s'
      continue
    endif
    let s:got = synIDattr(synID(s:lnum, s:start + s:i + 1, 1), 'name')
    if empty(s:want) ? s:visible(s:got) : s:got !=# s:want
      call add(v:errors, string(s:case) . ' at "' . s:text[s:i] . '": got ' . s:got)
      break
    endif
  endfor
endfor

if !empty(v:errors)
  call writefile(v:errors, '/dev/stderr')
  cquit
endif
qa!
