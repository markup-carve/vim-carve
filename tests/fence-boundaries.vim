" Run with vim -Nu NONE --cmd 'set rtp^=.' -es -S tests/fence-boundaries.vim
syntax on
setlocal syntax=carve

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

call s:check(['```php', 'echo "unfinished', '```', '# Heading'],
      \ {2: 'phpDefine', 3: 'carveCodeFence', 4: 'carveHeading1'})
for [tag, payload] in [['php', "echo 'unfinished"], ['php', '/*'], ['php', '<<<TXT'], ['ts', '/*']]
  call s:check(['::: figure', '````' . tag, payload, '```', '`````', ':::', '^ cap'],
        \ {5: 'carveCodeFence', 6: 'carveFigureGroupFence', 7: 'carveCaption'})
endfor

call s:check(['::: figure', '- a', 'lazy', '', ' :::', '^ cap', ':::', '^ outer'],
      \ {5: 'carveDivFence', 7: 'carveFigureGroupFence', 8: 'carveCaption'})
call s:check(['```ts', '/** @param foo */', '```'], {3: 'carveCodeFence'})
if hlexists('typescriptDocComment')
  call assert_true(index(map(synstack(2, 1), 'synIDattr(v:val, "name")'), 'typescriptDocComment') >= 0)
endif

for [sigil, group] in [['|', 'carveLineBlock'], ['\', 'carveLocalHardBreak'], ['>', 'carveFencedQuote']]
  call s:check(['::: figure', '::: ' . sigil, 'text', ':::', ':::', '^ cap'],
        \ {2: group, 4: 'carveDivFence', 5: 'carveFigureGroupFence', 6: 'carveCaption'})
endfor

call s:check(['::: figure', '  - item', '  :::', '^ cap'],
      \ {3: 'carveFigureGroupFence', 4: 'carveCaption'})
call s:check(['::: figure', '- item', '  ```text', '  payload', ':::', '^ cap'],
      \ {5: 'carveFigureGroupFence', 6: 'carveCaption'})
call s:check(['::: figure', '$$`unfinished', ':::', '^ cap'],
      \ {3: 'carveFigureGroupFence', 4: 'carveCaption'})
call s:check(['```php', 'echo "hi {$arr["key"]} bye";', '```'], {3: 'carveCodeFence'})
call assert_equal('phpStringDouble', synIDattr(synID(2, 17, 1), 'name'))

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
