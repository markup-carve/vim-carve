" Run with vim -Nu NONE --cmd 'set rtp^=.' -es -S tests/fence-boundaries.vim
set encoding=utf-8
syntax on
setlocal syntax=carve

" On a long line without a fence the fence patterns cost less than the markup.
" Runs first: Vim replaces a slow pattern after its first use.
if has('profile') || has('nvim')
  new
  setlocal syntax=carve
  call setline(1, repeat([repeat('some *plain* words ', 260), ''], 2))
  let cost = {'fence': 0.0, 'bold': 0.0}
  syntime on
  for lnum in range(1, 4)
    call synID(lnum, 4900, 1)
  endfor
  syntime off
  for row in split(execute('syntime report'), "\n")
    let name = matchstr(row, 'carve\w\+')
    let kind = name =~# 'Block' ? 'fence' : name ==# 'carveBold' ? 'bold' : ''
    if !empty(kind)
      let cost[kind] += str2float(matchstr(row, '[0-9.]\+'))
    endif
  endfor
  call assert_true(cost.fence < cost.bold, string(cost))
  bwipeout!
endif

function! s:check(lines, expected) abort
  silent %delete _
  call setline(1, a:lines)
  syntax sync fromstart
  for [line, group] in items(a:expected)
    call assert_equal(group, synIDattr(synID(str2nr(line), 1, 1), 'name'),
          \ printf('line %s in %s', line, string(a:lines)))
  endfor
endfunction

call s:check(['::: figure', '```text', ':::', '```', ':::', '^ cap'],
      \ {3: 'carveCodeBlock', 5: 'carveFigureGroupFence', 6: 'carveCaption'})
for opener in ['::: figure', '::: figure {#f}', ':::figure{.wide}']
  call s:check([opener, '::::', '^ cap'],
        \ {2: 'carveFigureGroupFence', 3: 'carveCaption'})
  for child in ['::: note', '::: figure', '::: {.panel}']
    call s:check([opener, child, '::: tip', 'text', ':::', ':::', ':::', '^ cap'],
          \ {5: 'carveDivFence', 6: 'carveDivFence', 7: 'carveFigureGroupFence', 8: 'carveCaption'})
  endfor
  for body in [['> ::: note', '> :::'], ['- item', 'lazy'], ['\:::', '\```'], [':::[]']]
    let close = len(body) + 2
    call s:check([opener] + body + [':::', '^ cap'],
          \ {close: 'carveFigureGroupFence', close + 1: 'carveCaption'})
  endfor
endfor

" A verbatim span closes only at a run as long as its opener.
function! s:column(lines, line, needle, expected) abort
  silent %delete _
  call setline(1, a:lines)
  syntax sync fromstart
  let col = stridx(getline(a:line), a:needle) + 1
  " Vim resumes from the last column it looked at, also in a changed line.
  call synID(a:line, 1, 1)
  call assert_equal(a:expected, synIDattr(synID(a:line, col, 1), 'name'),
        \ printf('%s in %s', a:needle, string(a:lines)))
endfunction
for [line, needle, group] in [
      \ ['See ``*bold* /path/`` now', 'bold', 'carveCode'],
      \ ['`a``b` *bold*', 'b`', 'carveCode'],
      \ ['`a``b` *bold*', 'bold', 'carveBold'],
      \ ['``` a *bold* ``', 'bold', 'carveBold'],
      \ ['`a *bold*', 'bold', 'carveBold'],
      \ ['$``a`*b*``', 'b*', 'carveMathInline'],
      \ ['$$``a`*b*``', 'b*', 'carveMathDisplay'],
      \ ['!``a`*b*``', 'b*', 'carveLiteralInline'],
      \ ['!`a *bold*', 'bold', 'carveBold'],
      \ ['`a` *bold* `b`{=html}', 'bold', 'carveBold'],
      \ ['`a` *bold* `b`{=html}', 'html', 'carveRawInline'],
      \ ['``a`b``{=html}', 'html', 'carveRawInline']]
  call s:column([line], 1, needle, group)
endfor
call s:column(['\\``a *bold*`'], 1, 'bold', 'carveBold')
call s:column(['\`` a *bold* `'], 1, 'bold', 'carveCode')
call s:column(['x `a', 'b` *bold*'], 2, 'b`', 'carveCodeNext')
call s:column(['x `a', 'b` *bold*'], 2, 'bold', 'carveBold')
call s:column(['$$`a', 'b', 'c` x'], 3, 'c`', 'carveMathDisplay')
call s:check(['$$`oops', '', '# H'], {3: 'carveHeading1'})
call s:check(['$$`oops', '# x', '', '# H'], {4: 'carveHeading1'})
call s:check(['  $$``a', '```', '``x``', '```', '# H'], {4: 'carveCodeFence', 5: 'carveHeading1'})
call s:check(['$$``', 'a', '``', '^ cap'], {4: ''})
call s:check(['$$`a`', '^ cap'], {2: 'carveCaption'})

call s:check(['```php', 'echo "unfinished', '```', '# Heading'],
      \ {2: 'phpDefine', 3: 'carveCodeFence', 4: 'carveHeading1'})
for [tag, payload] in [['php', "echo 'unfinished"], ['php', '/*'], ['php', '<<<TXT'], ['ts', '/*']]
  call s:check(['::: figure', '````' . tag, payload, '```', '`````', ':::', '^ cap'],
        \ {5: 'carveCodeFence', 6: 'carveFigureGroupFence', 7: 'carveCaption'})
endfor

call s:check(['::: figure', '- a', 'lazy', '', ' :::', '^ cap', ':::', '^ outer'],
      \ {5: 'carveDivFence', 7: 'carveFigureGroupFence', 8: 'carveCaption'})
" An include and a run of attribute blocks are blocks of their own.
call s:check(['{{ a.crv }}', '# H'], {1: 'carveIncludeDelim', 2: 'carveHeading1'})
call s:check(['{{ a.crv }} x', '# H'], {2: ''})
call s:check(['{{ a }} and {{ b }}', '# H'], {2: ''})
for line in ['{{ a b }}', '{{ #s }}', '{{ a @k: }}', '{_one_}{_two_}', '{{ "" }}', '{{ a"b }}', '{{ a #s#t }}', '{{ a @k:v@ }}']
  call s:check([line, '# H'], {2: ''})
endfor
for line in ['{{ "a }} b.crv" }}', '{{ a.crv #s @k:"v w" @l }}', '{{ a@k:v#1 }}', '{{ "a\"b" }}', "{{ \u201ca b\u201d }}", "{{ a @k:don't }}", '{.a}{k="}"}']
  call s:check([line, '# H'], {2: 'carveHeading1'})
endfor
call s:check(['- a', '{.a}{.b}', 'text', '- b'], {4: 'carveListBullet'})
call s:check(['{.a}{#x}', '# H'], {1: 'carveInlineAttr', 2: 'carveHeading1'})

call s:check(['```ts', '/** @param foo */', '```'], {3: 'carveCodeFence'})
if hlexists('typescriptDocComment')
  call assert_true(index(map(synstack(2, 1), 'synIDattr(v:val, "name")'), 'typescriptDocComment') >= 0)
endif

for [sigil, group] in [['|', 'carveLineBlock'], ['\', 'carveLocalHardBreak'], ['>', 'carveFencedQuote']]
  call s:check(['::: figure', '::: ' . sigil, 'text', ':::', ':::', '^ cap'],
        \ {2: group, 4: 'carveDivFence', 5: 'carveFigureGroupFence', 6: 'carveCaption'})
endfor

" Attributes and a comment may follow a row's last pipe; an escaped pipe ends none.
for row in ['| a | b |{.red}', '| a | %% hi', '| a |{.x} %% hi', '| a |{t="x|y"}', '| a \\|', '||']
  call s:check([row, '^ cap'], {1: 'carveTableSep', 2: 'carveCaption'})
  call s:check(['text', row, '^ cap'], {2: 'carveTableSep', 3: 'carveCaption'})
endfor
for row in ['| a \|', '| a |%% hi', '| ``a | %% x``', '| a | %% b | c', '| a |{x', '|', '| a |  {.red}', '| a |{}']
  call s:check([row, '^ cap'], {1: '', 2: ''})
endfor
call s:check(['| a |{t="x}y"}', '^ cap'], {2: 'carveCaption'})
for [line, needle, group] in [
      \ ['| a %% note | *yes* |', 'yes', 'carveBold'],
      \ ['| a %% note | *yes* |', 'note', 'carveTableComment'],
      \ ['| *a `x|y` b* |', 'b*', 'carveBold'],
      \ ['| *a \|* |', 'a', 'carveBold'],
      \ ['| a %% note \| *hidden* | *yes* |', 'hidden', 'carveTableComment'],
      \ ['| a %% `x|y` hidden | *yes* |', 'hidden', 'carveTableComment'],
      \ ['| a %% `x|y` hidden | *yes* |', 'yes', 'carveBold'],
      \ ['| *a `x` | `y` b* |', 'b*', 'carveTable'],
      \ ['| *a ``x|y`` b* |', 'b*', 'carveBold'],
      \ ['| a %% x ` y | ``z`` *yes* |', 'yes', 'carveBold'],
      \ ['| *a ````x```|y```` b* |', 'b*', 'carveBold'],
      \ ['| a %% ````x | `a` *yes* |', 'yes', 'carveBold'],
      \ ['| *a ``````x|y`````` b* |', 'b*', 'carveBold'],
      \ ['| *a \``x|y` b* |', 'b*', 'carveBold'],
      \ ['| a | %% see `x`', 'see', 'carveTableComment'],
      \ ['| *hello|* |', 'hello', 'carveTable']]
  call s:column([line], 1, needle, group)
endfor
call s:check(['| a |', '+ b |', '^ cap'], {2: 'carveTableContinuationMarker', 3: 'carveCaption'})
call s:check(['| a |', '+ b \|'], {2: ''})

call s:check(['::: figure', '  - item', '  :::', '^ cap'],
      \ {3: 'carveFigureGroupFence', 4: 'carveCaption'})
call s:check(['::: figure', '- item', '  ```text', '  payload', ':::', '^ cap'],
      \ {5: 'carveFigureGroupFence', 6: 'carveCaption'})
call s:check(['::: figure', '$$`unfinished', ':::', '^ cap'],
      \ {3: 'carveFigureGroupFence', 4: 'carveCaption'})
call s:check(['```php', 'echo "hi {$arr["key"]} bye";', '```'], {3: 'carveCodeFence'})
call assert_equal('phpStringDouble', synIDattr(synID(2, 17, 1), 'name'))

" A fence behind a list marker owns its body, its closer and nothing after it.
for [marker, pad] in [['- ', '  '], ['1. ', '   '], ['- [x] ', '  '], ['-{.c} ', '  ']]
  for [tag, group] in [['', 'carveCodeBlock'], ['text', 'carveCodeBlock'], [' =html', 'carveRawBlock'], ['math', 'carveMathBlock']]
    call s:check([marker . '```' . tag, pad . '# x', pad . '```', '', '# H'],
          \ {1: marker[0] ==# '1' ? 'carveListNumber' : 'carveListBullet', 2: group, 3: 'carveCodeFence', 5: 'carveHeading1'})
  endfor
endfor
" Behind several markers as well (C2-B-057). An unclosed one ends at a line that is
" not indented past the last marker.
for [marker, width] in [['- - ', 4], ['1. - ', 5], ['- - - ', 6], ['- - [x] ', 4], ['-   - ', 6],
      \ ['  - - ', 6], ['- 10. ', 6], ['- [ ] - ', 8], ['- -{.c} ', 4], ['-{.a .b} - ', 11]]
  for [tag, group] in [['', 'carveCodeBlock'], ['text', 'carveCodeBlock'], [' =html', 'carveRawBlock'], ['math', 'carveMathBlock']]
    let pad = repeat(' ', width)
    call s:check([marker . '```' . tag, pad . '# x', '', pad . 'y', pad . '```', '', '= Real'],
          \ {2: group, 4: group, 5: 'carveCodeFence', 7: 'carveHeading1'})
  endfor
endfor
call s:column(['- - ```js', '    x = 1', '    ```', '', '= Real'], 2, '1', 'javaScriptNumber')
call s:check(['- - ```js', '    x', '    ```', '', '= Real'], {3: 'carveCodeFence', 5: 'carveHeading1'})
call s:check(['- - ```', '   x', '  - b', '', '= Real'], {2: 'carveCodeBlock', 3: 'carveListBullet', 5: 'carveHeading1'})
call s:check(['  - 10. ```', '     x', '    - b'], {2: 'carveCodeBlock', 3: 'carveListBullet'})
call s:check(['- - ```', '- b', '', '= Real'], {2: 'carveListBullet', 4: 'carveHeading1'})
call s:check(['- - a ``` b', '', '= Real'], {3: 'carveHeading1'})
call s:column(['- `code` - ```js', '  *inside*'], 2, 'inside', 'carveBold')
call s:column(['- - ```js "Title"', '    x'], 1, 'Title', 'carveCodeTitle')
call s:column(['- - ```js {.a}', '    x'], 1, 'a}', 'carveAttrClass')
call s:check(['- ```js', '  /*', '  ```', '# H'], {3: 'carveCodeFence', 4: 'carveHeading1'})
call s:check(['- ```', '  a', '', '  b', '- z', '', '# H'],
      \ {4: 'carveCodeBlock', 5: 'carveListBullet', 7: 'carveHeading1'})
call s:column(['- a', '', '  -{_u_} x'], 3, 'u', 'carveForcedUnderline')
call s:check(['-  [x] ```', '  *a*', '', '# H'], {4: 'carveHeading1'})
call s:column(['-  [x] ```', '  *a*'], 2, 'a', 'carveBold')
call s:check(['e.g. ```', '', '# H'], {3: 'carveHeading1'})
call s:check(['- a ``` b', '', '# H'], {3: 'carveHeading1'})

" A comment block closes at a bare run of at least the opener's length.
call s:check(['%%% note', 'x', '%%%%', '# H'], {2: 'carveCommentBlock', 3: 'carveCommentFence', 4: 'carveHeading1'})
call s:check(['%%%', '%%% TODO', '*x*', '%%%', '# H'],
      \ {2: 'carveCommentBlock', 3: 'carveCommentBlock', 4: 'carveCommentFence', 5: 'carveHeading1'})
call s:check(['%%%%', '%%%', 'x', '%%%%', '# H'], {2: 'carveCommentBlock', 3: 'carveCommentBlock', 5: 'carveHeading1'})

" A line block opens no block but a comment block.
call s:check(['::: |', '```js', '# x', ':::', '', '# H'], {3: '', 4: 'carveDivFence', 6: 'carveHeading1'})
call s:check(['::: |', '%%%', 'x', '%%%', 'y', ':::', '# H'],
      \ {3: 'carveCommentBlock', 6: 'carveDivFence', 7: 'carveHeading1'})
call s:check(['  ::: |', '  ```', '```', ':::', '# H'], {4: 'carveDivFence', 5: 'carveHeading1'})
call s:check(['::: |', '%%% note', '%%% end', ':::', '# H'], {4: 'carveDivFence', 5: 'carveHeading1'})
call s:check(['- a', '', '  %%% note', '  %%% end', '- b', '', '# H'],
      \ {4: 'carveListCommentBlock', 5: 'carveListBullet', 7: 'carveHeading1'})
call s:check(['- a', '', '  %%%', '  x', '%%%', '- b'], {5: 'carveCommentFence', 6: 'carveListBullet'})
call s:check(['- a', '', '  %%%', ' # hidden', '  %%%', '- b'],
      \ {4: 'carveListCommentBlock', 5: 'carveCommentFence', 6: 'carveListBullet'})
call s:check(['::: |', '  %%%', '*x*', '%%%', '*y*', ':::'],
      \ {3: 'carveCommentBlock', 4: 'carveCommentFence', 5: 'carveDelim'})
call s:check(['::: figure', '- a', '', '  ::: |', '  x', '- b', ':::'], {6: 'carveListBullet'})
call s:check(['- a', '  - b', '  ::: |', '  - y', '- c'], {4: '', 5: 'carveListBullet'})
call s:check(['- a', '', "\t::: |", "\tx", '- b'], {5: 'carveListBullet'})
call s:check(['::: figure', '- a', '  - b', '    ::: |', '    x', '  - c', '- d', ':::'],
      \ {6: 'carveListBullet', 7: 'carveListBullet', 8: 'carveFigureGroupFence'})
call s:check(['- a', '  - b', '  %%% x', '  y', '  %%%', '  - z', '- c'],
      \ {4: 'carveCommentBlock', 5: 'carveCommentFence', 6: 'carveListBullet', 7: 'carveListBullet'})
call s:check(['- a', '', '  - b', '', '    %%% x', '   y', '  - c', '- d'],
      \ {6: 'carveListCommentBlock', 7: 'carveListBullet', 8: 'carveListBullet'})
call s:check(['- ```', '  a', '  ```', '^ cap'], {4: ''})
call s:check(['- - ```js', '    x', '  - b', '', '# H'], {5: 'carveHeading1'})
call s:check(['- ```', '  a', '  ```', '  ^ cap'], {4: 'carveListCaption'})
call s:check(['- a', '', '  ::: |', '  x', '- b', '', '# H'], {5: 'carveListBullet', 7: 'carveHeading1'})

call s:check(['- $$`oops', '- *b*', '  - $$`x', 'y`', '- c'],
      \ {2: 'carveListBullet', 4: 'carveListMathDisplay', 5: 'carveListBullet'})
call s:check(['- a', '', '  x `', '  ```', '  b', '  ```', '- c'],
      \ {4: 'carveCodeFence', 6: 'carveCodeFence', 7: 'carveListBullet'})
call s:check(['- a ` foo ``ok``', '- b `c`'], {2: 'carveListBullet'})
call s:check(['x `a', '- b` c'], {2: 'carveCodeLines'})
call s:check(['![pic](url) text `a', '- b` c'], {2: 'carveCodeLines'})
call s:check(['x `a ``` b', 'c` d', '', '# H'], {2: 'carveCodeNext', 4: 'carveHeading1'})

" A tilde run opens nothing, in a quote either.
call s:check(['> ~~~', '> x', '> ~~~'], {1: 'carveQuotePrefix', 2: 'carveQuotePrefix'})

" Emphasis reads word boundaries and its own delimiter as the engine does
" (C2-I-047, C2-I-053).
set encoding=utf-8
for [text, want] in [['é/x/', ''], ['漢*字*', ''], ['ế/x/', ''], ['/x/ế', ''], ['1/x/', ''],
      \ ['/usr/bin/', ''], ['*a*b*', ''], ['/a b/c d/', ''], ['/漢/字/', ''], ['*a\*', ''],
      \ ['_/ok/', '_{ok}'], ['a_*b*', 'a_{b}'], ['-/x/', '-{x}'], ['/etc/ or /usr/bin/', '{etc} or /usr/bin/'],
      \ ['*a\* b*', '{a\* b}'], ['/a\/b c/ d', '{a\/b c} d'], ['*a\\* b*', '{a\\} b*'],
      \ ['/a `x/y` b/', '{a `x/y` b}'], ['/a [x/y][r] b/', '{a [x/y][r] b}'], ['/a [x/y]{.c} b/', '{a [x/y]{.c} b}'],
      \ ['/a :kbd[x/y] b/', '{a :kbd[x/y] b}'], ['/a [^x/y] b/', '{a [^x/y] b}'], ['/a {k=x/y} b/', '{a {k=x/y} b}'],
      \ ['/a {=x/y=} b/', '{a {=x/y=} b}'], ['/a [x/y] b/', ''], ['/a [see][a/b] b/', '{a [see][a/b] b}'],
      \ ['/a ```x `` p/q``` b/', '{a ```x `` p/q``` b}'], ['/a ``x ` p/q`` b/', '{a ``x ` p/q`` b}'],
      \ ['،/x/', '،{x}'], ['ی،*b*', 'ی،{b}'], ['की/x/', 'की{x}'], ['ی/x/', ''], ['*किताब*ें x', '']]
  for text in [text, '| ' . text . ' |']
    silent %delete _
    call setline(1, text)
    let got = ''
    let open = 0
    for col in range(1, strlen(text))
      if synIDattr(synID(1, col, 1), 'name') ==# 'carveDelim' && text[col - 1] =~# '[*/]'
        let got .= open ? '}' : '{'
        let open = !open
      else
        let got .= text[col - 1]
      endif
    endfor
    call assert_equal(text[0] ==# '|' ? '| ' . (want ==# '' ? text[2:-3] : want) . ' |' : (want ==# '' ? text : want), got)
  endfor
endfor
" A delimiter between two letters rules out a run over the line break too.
call s:check(['/usr/bin', '/x/'], {1: '', 2: 'carveDelim'})
call s:check(['*a b', 'c\* d* e'], {1: 'carveDelim', 2: 'carveBold'})
" A code span over the line break holds one as well.
call s:check(['/a `x/y', 'z` b/'], {1: 'carveDelim'})

" An indented heading, unless it is a lazy line of the text above it.
call s:check(['  # H', '', "\t## H", '', '   === H'], {1: 'carveHeading1', 3: 'carveHeading2', 5: 'carveHeading3'})
call s:check(['{.c}', '  # H', '%% c', ' # H', '```', 'x', '```', '  # H'], {2: 'carveHeading1', 4: 'carveHeading1', 8: 'carveHeading1'})
call s:check(['::: note', '  # H', ':::', '  # H'], {2: 'carveHeading1', 4: 'carveHeading1'})
call s:check(['  # A', '  ## B', ' # C', '', '| a | b | %% c', '  # D', '', '  # A', '   # b'],
      \ {1: 'carveHeading1', 2: 'carveHeading2', 3: 'carveHeading1', 6: 'carveHeading1', 8: 'carveHeading1', 9: ''})
call s:check(['---', 'a: b', '---', '  # A', '  # B'], {3: 'carveFrontmatterFence', 4: 'carveHeading1', 5: 'carveHeading1'})
call s:check(['a', '  # b', '', '# A', '  # b', '', '  a', '  # b', '', '> q', '  # b'], {2: '', 5: '', 8: '', 11: ''})

" A metadata block with a format name below the start of the file.
call s:check(['p', '', '--- yaml', 'a: *b*', '', '# c', '---', '# H'],
      \ {3: 'carveFrontmatterFence', 4: 'carveFrontmatter', 6: 'carveFrontmatter', 7: 'carveFrontmatterFence', 8: 'carveHeading1'})
call s:check(['- a', '', '---toml', 'a', '---', '', '{.c}', '--- x', 'a'], {3: 'carveFrontmatterFence', 8: 'carveFrontmatterFence', 9: 'carveFrontmatter'})
call s:check(['p', '--- yaml', 'a', '---', '# b', '', '---', 'a', '', '  --- yaml', '', '--- a-b'],
      \ {2: 'carveTypography', 3: '', 7: 'carveTypography', 8: '', 10: '', 12: 'carveTypography'})
call s:check(['::: figure', '', '--- yaml', 'a', ':::', '', '# H'], {3: 'carveTypography', 5: 'carveFigureGroupFence', 7: 'carveHeading1'})

" An unmatched backtick on a long line stays within 'maxmempattern' (E363).
let v:errmsg = ''
let long = repeat('plain words ', 420)
silent! call s:check(['x `a ' . long, 'more ' . long, '', '# H'], {1: '', 4: 'carveHeading1'})
silent! call s:check(['- x `a ' . long, '  more ' . long, '- b'], {3: 'carveListBullet'})
silent! call s:check(['a ' . repeat('```` ', 4000), 'b', '', '# H'], {1: '', 4: 'carveHeading1'})
silent! call s:check(['x `a', '|' . repeat('b', 6000) . '`', '', '# H'], {2: 'carveCodeNext', 4: 'carveHeading1'})
silent! call s:check(['| a ' . repeat('b', 60000) . ' |', '^ cap'], {2: 'carveCaption'})
call assert_equal('', v:errmsg)

" A table row with many backtick runs or stars colors in a fraction of a second.
for cell in [repeat('```` ', 400), repeat('*a ', 1600), repeat('*a ```` ', 400)]
  silent %delete _
  call setline(1, ['x `a', '| ' . cell . '|'])
  let start = reltime()
  for col in range(1, col([2, '$']))
    call synID(2, col, 1)
  endfor
  let seconds = reltimefloat(reltime(start))
  call assert_true(seconds < 4, printf('row of %s took %.1f s', cell[:7], seconds))
endfor

" A delimiter without a closer stays in its cell, however long the cell is.
for text in ['*' . repeat('a', 300), '/' . repeat('a', 300), repeat('*a ', 300), repeat('/a ', 300)]
  call s:check(['| ' . text . ' | b |', '# end' . text[0]], {2: 'carveHeading1'})
endfor
call s:check(['| *' . repeat('a', 500) . '* | b |'], {1: 'carveTableSep'})
call assert_equal('carveBold', synIDattr(synID(1, 400, 1), 'name'))

" A jump into a long code block sees its opener.
silent %delete _
call setline(1, ['```text'] + repeat(['x'], 450) + ['# in', '```', '', '# out'])
setlocal syntax=carve
call assert_equal('carveCodeBlock', synIDattr(synID(452, 1, 1), 'name'))
call assert_equal('carveHeading1', synIDattr(synID(455, 1, 1), 'name'))

" A jump into a longer one tells code from text by the fences below.
function! s:jump(lines, expected) abort
  for [line, group] in items(a:expected)
    silent %delete _
    call setline(1, a:lines)
    setlocal syntax=carve
    call assert_equal(group, synIDattr(synID(str2nr(line), 1, 1), 'name'),
          \ printf('jump to line %s of %s', line, string(filter(copy(a:lines), 'v:val !=# "text"'))))
  endfor
endfunction
let text = repeat(['text'], 3000)
for opener in ['```txt', '```js', '```', '- ```', '- - ```js']
  call s:jump([opener] + text + ['# in', '```', '', '# H'],
        \ {1500: 'carveCodeBlock', 3002: 'carveCodeBlock', 3003: 'carveCodeFence', 3005: 'carveHeading1'})
endfor
call s:jump(['```'] + text + ['# in', '', '```', '', '```js', 'x', '```'], {3002: 'carveCodeBlock'})
call s:jump(['```'] + text + ['# in', '```', '', '```', 'x', '```', '# H', '- ```', '  x', '  ```'],
      \ {3002: 'carveCodeBlock', 3006: 'carveCodeBlock', 3008: 'carveHeading1'})
" A longer fence holds shorter ones.
let inner = ['```js', 'x', '```', '# in', '```', '# in', '```']
call s:jump(['````md'] + text + inner + ['````', '# H'], {3005: 'carveCodeBlock', 3007: 'carveCodeBlock', 3010: 'carveHeading1'})
call s:jump(text + ['', '# H', '````', '```', 'x', '````', '# H'], {3002: 'carveHeading1', 3005: 'carveCodeBlock', 3007: 'carveHeading1'})
" Text stays text: in front of blocks, of an opener without a closer and of a run
" that is no fence.
for below in [['```', 'x', '```'], ['```js', 'x', '```'], ['- ```', '  x', '  ```'], ['```'], ['```', 'x'], ['````'],
      \ ['> ```', '> x', '> ```'], ['~~~'], ['a ```'], ['``` a ` b'], ['```', 'x', '```', '', '```js', 'x']]
  call s:jump(text + ['', '# H', ''] + below, {3002: 'carveHeading1'})
endfor
" The sync rules of the included languages do not apply.
call assert_notmatch('C-style', execute('syntax sync'))

" The same in a quote.
let quoted = repeat(['> text'], 180)
for opener in ['> ```js', '> ```', '> > ```js']
  let mark = matchstr(opener, '^[> ]*')
  let block = [opener] + map(copy(quoted), 'mark . "x"') + [mark . '```', mark, mark . '# H', '', '# H']
  call s:jump(block, {182: 'carveCodeFence', 186: 'carveHeading1'})
  call s:jump(block + ['> ```js', '> x', '> ```'], {181: 'carveQuotePrefix', 186: 'carveHeading1'})
  silent %delete _
  call setline(1, block)
  setlocal syntax=carve
  call assert_equal(['carveQuotedCodeBlock', 'carveQuotedHeading'],
        \ [synIDattr(synID(181, len(mark) + 1, 1), 'name'), synIDattr(synID(184, len(mark) + 1, 1), 'name')])
endfor
for below in [['> ```', '> x', '> ```'], ['> ```js', '> x', '> ```'], ['>', '> ```', '> x'], ['> a ``` b'], ['', '```', 'x', '```']]
  silent %delete _
  call setline(1, quoted + ['>', '> # H', '>'] + below)
  setlocal syntax=carve
  call assert_equal('carveQuotedHeading', synIDattr(synID(182, 3, 1), 'name'), string(below))
endfor

" A code block around a quote wins. A list item opens a fence as well. A line of code may
" end in `>`, a longer fence holds shorter ones, and depth and spacing of the markers count.
call s:jump(['```md'] + quoted + ['> ```', 'x', '```', '# H'], {185: 'carveHeading1'})
let head = ['>', '> # H', '>']
for [above, below] in [[quoted, ['> - ```js', '>   x', '>   ```']], [quoted, ['> x', '>> ```']],
      \ [['> ```html'] + quoted + ['> </div>', '> ```'], []],
      \ [['> ````md'] + quoted + ['> ```js', '> x', '> ```', '> ````'], []],
      \ [['> ```'] + quoted + ['> > ```', '> x', '> ```'], []]]
  silent %delete _
  call setline(1, above + head + below)
  setlocal syntax=carve
  call assert_equal('carveQuotedHeading', synIDattr(synID(len(above) + 2, 3, 1), 'name'), string([above[0], below]))
endfor

" The language keeps its colors when its opener is up to 75 lines above the screen.
call s:jump(text + ['```csv'] + repeat(['a,b'], 110) + ['```'], {3050: 'carveCsvField'})

" A jump costs the same in a file of any length. It must stay below 'redrawtime',
" or Vim switches the highlighting off. Compared are sizes, not seconds.
function! s:cost(lines) abort
  let best = 1.0e9
  for run in range(3)
    silent %delete _
    call setline(1, a:lines)
    setlocal syntax=carve
    let start = reltime()
    for lnum in range(line('$') - 40, line('$'))
      call synID(lnum, 1, 1)
      call synID(lnum, col([lnum, '$']) - 1, 1)
    endfor
    let best = min([float2nr(best * 1.0e6), float2nr(reltimefloat(reltime(start)) * 1.0e6)]) / 1.0e6
  endfor
  return best
endfunction
let row = '| some *bold* | text /it/ | `code` | a [l](u) | b *c* | plain |'
for [kind, unit] in [['table', [row]], ['prose', [repeat('some *plain* words and /more/ of them ', 12), '']],
      \ ['list', ['- item *a*', '  - item `b` /c/']], ['code', ['let a = "x" // *b*']]]
  let edge = kind ==# 'code' ? ['```js'] : []
  let small = s:cost(edge + repeat(unit, 160 / len(unit)))
  let large = s:cost(edge + repeat(unit, 3000 / len(unit)))
  call assert_true(large < 2.5 * small, printf('%s: %.3f s for a jump in 3000 lines, %.3f s in 160', kind, large, small))
endfor

let g:carve_fenced_languages = ['xml']
setlocal syntax=carve
call s:check(['```xml', '<![CDATA[', 'Hello > world', ']]>', '```', '# Title'],
      \ {3: 'xmlCdata', 5: 'carveCodeFence', 6: 'carveHeading1'})

let g:carve_fenced_languages = ['cpp', 'cs']
setlocal syntax=carve
call s:check(['```cpp', 'R"tag(hello "test" world)tag"', '```', '```cs', '"""', 'hello', '"""', '```'],
      \ {3: 'carveCodeFence', 8: 'carveCodeFence'})
if hlexists('cppRawString')
  call assert_equal('cppRawString', synIDattr(synID(2, 8, 1), 'name'))
endif
if hlexists('csRawString3')
  call assert_equal('csRawString3', synIDattr(synID(6, 1, 1), 'name'))
endif

if !empty(v:errors)
  call writefile(v:errors, '/dev/stderr')
  cquit
endif
qa!
