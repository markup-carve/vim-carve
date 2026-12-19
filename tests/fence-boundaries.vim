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

if !empty(v:errors)
  call writefile(v:errors, '/dev/stderr')
  cquit
endif
qa!
