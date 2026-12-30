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
      \ 'carveTableRowContinuation': 'as carveTable',
      \ 'carveSpanText': 'brackets with an invalid attribute block are text',
      \ 'carveSpanBadAttr': 'as carveSpanText',
      \ 'carveBehindTable': 'as carveTable',
      \ 'carveQuotedTable': 'as carveTable',
      \ 'carveTableContinuation': 'as carveTable',
      \ 'carveTableText': 'an unclosed delimiter in a cell',
      \ 'carveInclude': 'the padding between the parts of a directive',
      \ 'carveFigureGroup': 'holds other blocks',
      \ 'carveParagraph': 'transparent',
      \ 'carveDefList': 'transparent',
      \ 'carveNestedDiv': 'transparent',
      \ 'carveFigureLine': 'transparent',
      \ 'carveLineBlockBody': 'transparent',
      \ 'carveTableNoSpan': 'transparent',
      \ 'carveFootDefMarker': 'transparent',
      \ 'carveLiteralText': 'transparent',
      \ 'carveBehindLineBlock': 'transparent',
      \ 'carveListDefRest': 'transparent',
      \ 'carveQuotedDefList': 'transparent',
      \ 'carveQuotedDefLine': 'as carveBlockquote',
      \ 'carveQuoteBelowHeading': 'as carveBlockquote',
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
      \ [['| a | < |'], 1, '<', 'carveTableSpan'],
      \ [['| < | a |'], 1, '<', ''],
      \ [['| a |', '| ^ |'], 2, '^', 'carveTableSpan'],
      \ [['| a |', '|{.c} ^ |'], 2, '^', 'carveTableSpan'],
      \ [['| a |', '| ^ x |'], 2, '^', ''],
      \ [['| ^ | a |'], 1, '^', ''],
      \ [['|= a |', '| ^ |'], 2, '^', ''],
      \ [['+ a |'], 1, '+', ''],
      \ [['- - %%%', '    a', '  - *b*'], 3, 'b', 'carveBold'],
      \ [['- a', '  b', '> = c'], 3, '> = c', ''],
      \ [['a', '> = c'], 2, '> = c', ''],
      \ [['= a', '> = c'], 2, '= c', 'carveQuotedHeading'],
      \ [['> | a | ^ |'], 1, '^', ''],
      \ [['- a', '  b', '> - c'], 3, '> - c', ''],
      \ [['- a', '  b', '  :: c'], 3, ':: c', ''],
      \ [['= a', '  b', '> | c |'], 3, '|', 'carveTableSep'],
      \ [['= a', '  b', '> c', '^ d'], 4, 'd', 'carveCaption'],
      \ [['- a', '  b', '  > c'], 3, '> c', ''],
      \ [['| a |', '+ b |', '+ c |'], 3, '+', 'carveTableContinuationMarker'],
      \ [['|= a |', '|= b \|', '^ c'], 3, '^ c', ''],
      \ [['| a |', '+ b |', '| ^ |'], 3, '^', 'carveTableSpan'],
      \ [['| a \| < |'], 1, '<', ''],
      \ [['| a \\| < |'], 1, '<', 'carveTableSpan'],
      \ [['| a |', '| b \| ^ |'], 2, '^', ''],
      \ [['- | < | a |'], 1, '<', ''],
      \ [['- | a | < |'], 1, '<', 'carveTableSpan'],
      \ [['| a |', '+ ^ | < |'], 2, '^', ''],
      \ [['(@user) x'], 1, '@user', 'carveMention'],
      \ [['"#tag"'], 1, '#tag', 'carveTag'],
      \ [['a {title="@user"}'], 1, '@user', ''],
      \ [['a {title="b,@user"}'], 1, '@user', ''],
      \ [['_@user_'], 1, '@user_', 'carveMention'],
      \ [['{#a}#b'], 1, '#b', 'carveTag'],
      \ [['a@user b#tag'], 1, 'a@user b#tag', ''],
      \ [["\u6f22@user"], 1, '@user', ''],
      \ [['\@user'], 1, 'user', ''],
      \ [['</#a|text>'], 1, '</#a|text>', ''],
      \ [['</#a|@user>'], 1, '</#a|@user>', ''],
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
      \ [['- | a |', '  | ^ |'], 2, '^', 'carveTableSpan'],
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
      \ [['{.a}{k=v}{#b}', '# T'], 1, '#b', 'carveAttrId'],
      \ [['- a', '  > %%%', '  > x', '  > %%%', '  > *c*'], 5, 'c', 'carveBold'],
      \ [['- # a', '    b', '  > %%%', '  > x', '  > %%%', '  > *c*'], 6, 'c', 'carveBold'],
      \ [['> > %%%', '> > a', '> %%%', '> *c*'], 4, 'c', 'carveBold'],
      \ [['  > %%%', '> *a*', '> %%%', '> *b*'], 4, 'b', 'carveBold'],
      \ [['> - > %%%', '>   > *c*', '>   > %%%', '>   > *d*'], 4, 'd', 'carveBold'],
      \ [['> a', '> > %%%', '> > *x*', '> > %%%'], 3, 'x', 'carveBold'],
      \ [['# a', '  b', '  > %%%', '  > *x*', '  > %%%'], 4, 'x', 'carveBold'],
      \ [['| a | b |', '%% c', '| ^ | d |'], 3, '^', 'carveTableSpan'],
      \ [['a {k="x|@y"}'], 1, '@y', ''],
      \ [['= a', '  b', '> ```txt', '> *c*', '> ```', '> *d*'], 4, '*c*', 'carveQuotedCodeBlock'],
      \ [['= a', '  b', '> ```txt', '> *c*', '> ```', '> *d*'], 6, 'd', 'carveBold'],
      \ [['= a', '  b', '> %%%', '> *c*', '> %%%', '> *d*'], 6, 'd', 'carveBold'],
      \ [[': ```txt', '  *a*'], 2, 'a', 'carveBold'],
      \ [['- a', '', '  [^x]: ```txt', '  *a*'], 4, 'a', 'carveBold'],
      \ [['- > %%%', '  > > %%%', '  > *a*', '  > %%%', '  > *b*'], 3, '*a*', 'carveBehindQuotedComment'],
      \ [['- > %%%', '  > > %%%', '  > *a*', '  > %%%', '  > *b*'], 5, 'b', 'carveBold'],
      \ [['- > > %%%', '  > *b*'], 2, 'b', 'carveBold'],
      \ [['> :: a', '> : %%%', '>   *b*', '>   %%%', '> : *c*'], 3, '*b*', 'carveBehindQuotedComment'],
      \ [['> :: a', '> : %%%', '>   *b*', '>   %%%', '> : *c*'], 5, 'c', 'carveBold'],
      \ [['> - ```txt', '>   *b*', '>   ```', '> *c*'], 2, '*b*', 'carveBehindQuotedCode'],
      \ [['> - ```txt', '>   *b*', '>   ```', '> *c*'], 4, 'c', 'carveBold'],
      \ [['> - ```txt', '>   *b*', '> *c*'], 3, 'c', 'carveBold'],
      \ [['- a', '> %%%', '> *b*', '> %%%'], 3, 'b', 'carveBold'],
      \ [['> a', '> %%%', '> *b*', '> %%%'], 3, '*b*', 'carveQuotedComment'],
      \ [[':: a', ': | b |', '  | ^ |'], 3, '^', 'carveTableSpan'],
      \ [['[^1]: | b |', '      | ^ |'], 2, '^', 'carveTableSpan'],
      \ [['a | b |', '', '| ^ |'], 3, '^', ''],
      \ [['- a {title="@b"}'], 1, '{title="@b"}', ''],
      \ [['- </#a|@b>'], 1, '</#a|@b>', ''],
      \ [['{k="@b"}', 'c'], 1, 'k=', 'carveAttrKey'],
      \ [['> :: a', '> : b', '^ c'], 3, '^ c', 'carveCaption'],
      \ [['> a', '> %%%', '> b', '> %%%', '^ c'], 5, '^ c', 'carveCaption'],
      \ [['- [x] = a', '> = b'], 2, '= b', 'carveQuotedHeading'],
      \ [['> | a |', '> | ^ |'], 2, '^', 'carveTableSpan'],
      \ [['|= a |', '|= ^ |', '| ^ |', '| ^ |'], 2, '^', 'carveTableSpan'],
      \ [['|= a |', '|= ^ |', '| ^ |', '| ^ |'], 3, '^', ''],
      \ [['|= a |', '|= ^ |', '| ^ |', '| ^ |'], 4, '^', 'carveTableSpan'],
      \ [['|= a | b |', '| ^ | c |'], 2, '^', 'carveTableSpan'],
      \ [['|{c}{-}|'], 1, '{c}', 'carveTableCellAttr'],
      \ [['- {k=v}', '  | a |'], 1, 'k=', 'carveAttrKey'],
      \ [['- {k=v} | a |'], 1, '{k=v} | a |', ''],
      \ [['- :: a', '  : b', '    c', '  : d'], 4, ':', 'carveDefMarker'],
      \ [['- :: a', '  : b', '', '  : d'], 4, ':', 'carveDefMarker'],
      \ [['- :: a', '  : b', '    c', '  :: d'], 4, ':: d', 'carveListDefTerm'],
      \ [['- a', '  :: b', '  : c'], 3, ': c', ''],
      \ [['> :: a', '> : b', '>   c', '> : d', '> :: e'], 2, ':', 'carveQuotedDefMarker'],
      \ [['> :: a', '> : b', '>   c', '> : d', '> :: e'], 4, ':', 'carveQuotedDefMarker'],
      \ [['> :: a', '> : b', '>   c', '> :: e'], 4, ':: e', 'carveQuotedDefTerm'],
      \ [['> a', '> :: b', '> : c'], 3, ': c', ''],
      \ [['- - %%%', '    *a*', '  - *b*'], 2, '*a*', 'carveBehindComment'],
      \ [['- - %%%', '    *a*', '  - *b*'], 3, 'b', 'carveBold'],
      \ [['- - %%%', '    a', '%%%', '', '= b'], 5, '= b', 'carveHeading1'],
      \ [['- > %%%', '  > *a*', '  > %%%', '  > *b*'], 2, '*a*', 'carveBehindQuotedComment'],
      \ [['- > %%%', '  > *a*', '  > %%%', '  > *b*'], 4, 'b', 'carveBold'],
      \ [['> %%%', '> *a*', '> %%%', '> *b*'], 2, '*a*', 'carveQuotedComment'],
      \ [['> %%%', '> *a*', '> %%%', '> *b*'], 4, 'b', 'carveBold'],
      \ [['> - %%%', '>   *a*', '>   %%%', '> *b*'], 2, '*a*', 'carveBehindQuotedComment'],
      \ [['> - %%%', '>   *a*', '>   %%%', '> *b*'], 4, 'b', 'carveBold'],
      \ [['> - %%%', '>   *a*', '> *b*'], 3, 'b', 'carveBold'],
      \ [['- ::: |', '  - a', '  :::', '- b'], 2, '- a', ''],
      \ [['- ::: |', '  - a', '  :::', '- b'], 4, '-', 'carveListBullet'],
      \ [['- ::: |', '  a', '- b'], 3, '-', 'carveListBullet'],
      \ [[':: a', ': - b'], 2, '-', 'carveBehindListBullet'],
      \ [['[^1]: - b'], 1, '-', 'carveBehindListBullet'],
      \ [['[^1]: b'], 1, ': b', 'carveFootDef'],
      \ [[':: a', ': ```txt', '  *b*', '  ```', ': c', '', '= d'], 3, '*b*', 'carveCodeBlock'],
      \ [[':: a', ': ```txt', '  *b*', '  ```', ': c', '', '= d'], 5, ':', 'carveDefMarker'],
      \ [[':: a', ': ```txt', '  *b*', '  ```', ': c', '', '= d'], 7, '= d', 'carveHeading1'],
      \ [[':: a', ': ```txt', '  *b*', ': c'], 4, ':', 'carveDefMarker'],
      \ [['[^1]: ```txt', '      *b*', '      ```', '', '*c*'], 2, '*b*', 'carveCodeBlock'],
      \ [['[^1]: ```txt', '      *b*', '      ```', '', '*c*'], 5, 'c', 'carveBold'],
      \ [[':: a', ': %%%', '  *b*', '  %%%', ': c'], 3, '*b*', 'carveBehindComment'],
      \ [[':: a', ': %%%', '  *b*', '  %%%', ': c'], 5, ':', 'carveDefMarker'],
      \ [['a', ': ```txt', '*b*'], 3, 'b', 'carveBold'],
      \ [['= a', '  b', '> = c'], 2, 'b', 'carveHeadingMore'],
      \ [['= a', '  b', '> = c'], 3, '>', 'carveQuotePrefix'],
      \ [['= a', '  b', '> = c'], 3, '= c', 'carveQuotedHeading'],
      \ [['= a', '  - b'], 2, '- b', 'carveHeadingMore'],
      \ [['= a', '  b', '> c', '^ d'], 4, '^ d', 'carveCaption'],
      \ [['= a', '  | b |'], 2, '|', 'carveTableSep'],
      \ [['- a', '  b', '> c', '^ d'], 4, '^ d', ''],
      \ [['- a', '  +', '> b'], 3, '> b', ''],
      \ [[':: a', '  > b'], 2, '> b', ''],
      \ [[':: a', '> b'], 2, '>', 'carveQuotePrefix'],
      \ [['[^a]: x', '> y'], 2, '> y', ''],
      \ [['[^a]: > x', '  > y'], 2, '>', 'carveQuotePrefix'],
      \ [['[a]: x', '> y'], 2, '>', 'carveQuotePrefix'],
      \ [['*[A]: x', '> y'], 2, '>', 'carveQuotePrefix'],
      \ [['- [a](b)', '> y'], 2, '> y', ''],
      \ [['> [a](b) x', '> # y'], 2, '# y', ''],
      \ [[' i) > $$x$$', '    > # y'], 2, '# y', ''],
      \ [[repeat('> ', 201) . 'a'], 1, repeat('> ', 200), 'carveQuotePrefix'],
      \ [[repeat('> ', 201) . 'a'], 1, '> a', ''],
      \ [['- a', '', '  [x]: u'], 3, ': u', ''],
      \ [['- a', '', '  [^x]: u'], 3, ': u', ''],
      \ [['  *[A]: u'], 1, '*', ''],
      \ [['#café @josé'], 1, '#café @josé', ''],
      \ [['-@user'], 1, '@user', 'carveMention'],
      \ [['x/@user'], 1, '@user', 'carveMention'],
      \ [['a@user b#tag'], 1, 'a@user b#tag', ''],
      \ [['a {title="by (@user)"}'], 1, '{title="by (@user)"}', ''],
      \ [['[a]{#b {c} d#}'], 1, 'b {c} d', 'carveCriticCom'],
      \ [[']{#?}'], 1, '{#?}', ''],
      \ [['@a,@bob'], 1, '@bob', 'carveMention'],
      \ [['|@user|#tag|'], 1, '@user', 'carveMention'],
      \ [['|@user|#tag|'], 1, '#tag', 'carveTag'],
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
