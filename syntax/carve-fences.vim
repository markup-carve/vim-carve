" Loaded by carve.vim after the inline rules so block openers win ties.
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
let s:list_tags = [['csv', 'csv'], ['tsv', 'tsv']]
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
  call add(s:list_tags, [s:pat, s:lang])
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

" An included region with extend overrides even a keepend on its host.
" Vim has no switch for this on :syntax include. Shadow those regions
" with the same contained rule minus extend. Later definitions win a tie.
" Discover group names once per language set. Listing all the keywords in
" a large language like PHP on every buffer load is expensive.
let s:injection_groups = get(s:, 'injection_groups', {})
" Listing order follows highlight IDs, which can differ from definition
" order. Keep specializations above their generic comment rules.
function! s:InjectionRules(listing) abort
  let rules = {}
  let group = ''
  for line in split(a:listing, "\n")
    if line =~# '^\S'
      let group = matchstr(line, '^\w\+\ze\s\+xxx ')
    endif
    if empty(group) || (stridx(line, ' extend ') < 0 && index(s:specializations, group) < 0)
      continue
    endif
    let rule = substitute(line, '^\%(\w\+\s\+xxx\)\=\s*', '', '')
    if rule =~# '^\%(matchgroup=\S\+ \)\=start=.*  contained '
      if !has_key(rules, group)
        let rules[group] = []
      endif
      let rule = substitute(rule, '  contained\>.*\zs extend ', ' ', '')
      " With extend removed, let interpolation own its inner quotes.
      if group =~# '^php\%(String\|Backtick\)'
        let rule = substitute(rule, ' keepend ', ' ', '')
      endif
      call add(rules[group], rule)
    endif
  endfor
  return rules
endfunction

let s:specializations = ['xmlCdata', 'xmlDocType', 'typescriptDocComment']
      \ + ['cppString', 'cppRawString']
      \ + map(range(3, get(g:, 'cs_raw_string_quote_count', 8)), '"csRawString" . v:val')

" Avoid materializing the large keyword tables of the bundled languages.
" For user-selected syntaxes discover additional extending groups once.
let s:bundled = map(copy(s:fenced_default), 'matchstr(v:val, "[^=]*$")')
let s:regions = ['phpIdentifierComplex', 'phpInterpDollarCurly1', 'phpInterpComplex',
      \ 'phpComment', 'phpStringDouble', 'phpStringSingle', 'phpBacktick', 'phpHereDoc',
      \ 'phpNowDoc', 'typescriptString', 'typescriptRegexpCharClass', 'typescriptRegexpString',
      \ 'typescriptComment', 'xmlComment'] + s:specializations

function! s:BoundInjections(languages) abort
  if empty(a:languages)
    return
  endif
  let key = string([&runtimepath, sort(keys(a:languages))])
  if empty(filter(keys(a:languages), 'index(s:bundled, v:val) < 0'))
    let names = filter(copy(s:regions), 'hlexists(v:val)')
    if empty(names)
      return
    endif
  elseif has_key(s:injection_groups, key)
    let names = s:injection_groups[key]
    if empty(names)
      return
    endif
  else
    let names = []
  endif
  let rules = s:InjectionRules(execute('syntax list ' . join(names)))
  let s:injection_groups[key] = keys(rules)
  let general = filter(keys(rules), 'index(s:specializations, v:val) < 0')
  for group in general + s:specializations
    for rule in get(rules, group, [])
      execute 'syntax region ' . group . ' ' . rule
    endfor
  endfor
endfunction
call s:BoundInjections(s:fenced_included)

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

" The `: ` of a description and the label of a footnote definition lead to a fence as well.
let s:lead = '\%(' . b:carve_fence_lead . '\|: \+\|\[\^[^]]\+\]: \+\)'
" The info string after the opening delimiter. Defined after the included
" languages so it wins the tie at the start of the opener's info string.
"
" It has to stay on the OPENER LINE: reachable from the payload it would colour
" a quoted string in the code as a fence title. Its pattern is anchored behind
" a delimiter run, so it stays put even where something reaches it anyway.
" Reject payload positions in constant time before checking the full opener.
execute 'syntax match carveCodeInfo /`\@1<=\%(^\s*' . s:lead . '*`\{3,}\)\@<=[^`].*$/ contained'
      \ . ' contains=carveCodeLang,carveRawFormat,carveCodeTitle,carveCodeLabel,carveOpenerAttr'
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

" The same fences directly behind list markers (C2-B-057). An unclosed one ends
" with its item, at a line that is not indented past the last marker. When the
" markers in front of that one take N columns, from 2 to 8, group N holds their
" first character. In front of a space, all groups in a row match when they are
" empty and `\z2\@!` when group 2 is not. Wider ones end with the outer item.
" The backtracking engine tests the backtick first. The other one looks back from
" every character, which takes a second on a line of 5,000.
let s:outer = ''
let s:indent = '\s\@=\z2\z3\z4\z5\z6\z7\z8'
for s:n in range(2, 8)
  let s:outer .= '\z(\S\).\{' . (s:n - 2) . '} \|'
  let s:indent .= '\|\z' . s:n . '\@! \{' . (s:n + 1) . '}'
endfor
function! s:BehindMarkers(char, opener, lead) abort
  return '\%#=1\%( \@1<=' . a:char . '\)\@=\%(^\z(\s*\)\%(' . a:lead . '\+' . a:opener . '$\)\@='
        \ . '\%(' . s:outer . a:lead . '*\)' . a:lead . '\)\@<=\z(' . a:char . '\{3,}\)'
endfunction
let s:fence_start = [s:BehindMarkers('`', '`\{3,}[^`]*', b:carve_fence_lead), s:BehindMarkers('`', '`\{3,}[^`]*', s:lead)]
let s:dedent = '\ze\%(\z1\%(' . s:indent . '\)\)\@!\s*\S/'
function! s:ListFence(group, tail, body, more) abort
  " Behind a description or a footnote label only the marker itself leads here.
  for [l:start, l:contained] in [[s:fence_start[0], ''], [s:fence_start[1], ' contained']]
    execute 'syntax region ' . a:group . l:contained . ' matchgroup=carveCodeFence'
          \ . ' start=/' . l:start . a:tail . '/'
          \ . ' end=/^\s*\z9`*\s*$/ end=/^' . s:dedent
          \ . ' keepend contains=carveCodeInfo,' . a:body . a:more
  endfor
endfunction
let s:caption = ' nextgroup=carveListCaption skipnl'
let s:plain = '\%([^`]*`\)\@!'
call s:ListFence('carveCodeBlock', s:plain, 'carveCodeBody', s:caption)
for [s:pat, s:lang] in s:list_tags
  call s:ListFence('carveCodeBlock_' . s:lang, s:plain . '\ze \=' . s:pat . '\%(\s\|{\|$\)',
        \ 'carveCodeBody_' . s:lang, s:caption)
endfor
call s:ListFence('carveRawBlock', '\ze\s*=[[:alnum:]_+\/-]\+\s*$', 'carveCodeBody', '')
call s:ListFence('carveMathBlock', '\zemath\s*$', 'carveCodeBody', s:caption)
" A comment block and a line block there end in the same way. The closer of a comment
" may stand at any indent (C2-B-109).
execute 'syntax region carveBehindComment contained matchgroup=carveCommentFence'
      \ . ' start=/' . s:BehindMarkers('%', '%\{3,}.*', s:lead) . '.*$/ end=/^\s*\z9%*\s*$/'
      \ . ' end=/^\%(\s*\z9%*\s*$\)\@!' . s:dedent . ' contains=carveTodo,@Spell'
execute 'syntax region carveBehindLineBlock contained transparent keepend matchgroup=carveLineBlock'
      \ . ' start=/' . s:BehindMarkers(':', ':\{3,} \+|\s*', s:lead) . ' \+|\s*$/ matchgroup=carveDivFence end=/^\s*\z9:*\s*$/'
      \ . ' matchgroup=NONE end=/^' . s:dedent . ' contains=@carveInline,carveCommentBlock,carveMathDisplay,@Spell'
unlet! s:dedent
execute 'syntax cluster carveBehindMarker add=carveBehindQuotedCode,carveRawBlock,carveMathBlock,carveCodeBlock'
      \ . join(map(copy(s:list_tags), '",carveCodeBlock_" . v:val[1]'), '')
unlet! s:plain s:caption s:pat s:lang s:list_tags s:outer s:indent s:fence_start s:n

" A fence inside a quote. Its body stays code, and it closes on a fence line
" at the same quote depth, or where that quote ends.
for [s:run, s:more] in [['`\{3,}', '`*']]
  execute 'syntax region carveQuotedCodeBlock matchgroup=carveCodeFence'
        \ . ' start=/^\z([ \t]*>\%( [ \t]*>\)*\) [ \t]*\z(' . s:run . '\).*$/'
        \ . ' end=/^\z1\%( [ \t]*\)\=\z2' . s:more . '\s*$/'
        \ . ' end=/^\%(\z1\%( \|$\)\)\@!/'
        \ . ' keepend contains=carveQuotePrefix,@NoSpell'
endfor
unlet! s:run s:more
" A comment block in a quote. Below text the quote is text. The lines above do not always
" tell that, so the block needs its closer within 100 lines of the same quote. Otherwise
" the closer of a fence that is text would hide what follows. The contained rule is for
" the line below a heading of several lines.
for [s:start, s:lead_in] in [['', '\%([ \t]*>\)\@=' . b:carve_text_above . '\z(\([ \t]*>\%( [ \t]*>\)*\)\)'], [' contained', '\z(\(>\%( [ \t]*>\)*\)\)']]
  execute 'syntax region carveQuotedComment' . s:start . ' matchgroup=carveCommentFence start=/\%#=1^' . s:lead_in
        \ . ' [ \t]*\z(\(%\{3,}\)\).*\%(\%(\n\1\%( .*\)\=\)\{-,99}\n\1\%( [ \t]*\)\=\2%*\s*$\)\@=/'
        \ . ' end=/^\z1\%( [ \t]*\)\=\z2%*\s*$/ end=/^\%(\z1\%( \|$\)\)\@!/'
        \ . ' keepend contains=carveQuotePrefix,carveTodo,@Spell nextgroup=carveCaption skipnl'
endfor
unlet s:lead_in
unlet s:start
" The same in a quote directly behind list markers, and behind a marker in a quote.
execute 'syntax region carveBehindQuotedComment contained matchgroup=carveCommentFence'
      \ . ' start=/\%#=1%\@=\%(^\s*' . s:lead . '\+\z(>\%( >\)*\) \)\@<=\z(%\{3,}\).*$/'
      \ . ' end=/^\s\+\z1\s*\z2%*\s*$/ end=/^\%(\s\+\z1\%( \|$\)\)\@!/ keepend contains=carveQuotePrefix,carveTodo,@Spell'
for [s:group, s:char, s:fence, s:body] in [['carveBehindQuotedComment', '%', 'carveCommentFence', '.*$/ contains=carveTodo,@Spell'],
      \ ['carveBehindQuotedCode', '`', 'carveCodeFence', '\%([^`]*`\)\@!/ contains=carveCodeInfo,@NoSpell']]
  let [s:tail, s:body] = split(s:body, '/')
  execute 'syntax region ' . s:group . ' contained matchgroup=' . s:fence
        \ . ' start=/\%#=1' . s:char . '\@=\%(^\z([ \t]*>\%( [ \t]*>\)*\) \z(\s*\)' . s:lead . '\+\)\@<=\z(' . s:char . '\{3,}\)' . s:tail . '/'
        \ . ' end=/^\z1\s*\z3' . s:char . '*\s*$/ end=/^\%(\z1\s*\z3' . s:char . '*\s*$\)\@!\ze\%(\z1 \z2\s\|\z1\s*$\)\@!/'
        \ . s:body . ',carveQuotePrefix'
endfor
unlet s:group s:char s:fence s:body s:tail
" The engine reads 200 quote levels.
syntax match carveQuotePrefix /^[ \t]*>\%( [ \t]*>\)\{,199}\%( \|$\)/ contained

" A jump starts 75 lines above the screen (1.5 times minlines; a table of 600 rows is too
" slow for 'redrawtime' with 500), where a closer looks like an opener.
" The fences below that line tell whether it is in a code block: an odd number
" of bare ones in front of a sure opener (an info string, a list marker, a longer
" fence) or of the end of the file. There the first one must follow a text line:
" one below a blank line may be an opener that has no closer yet. Fences of four
" or more backticks count by themselves, as their payload may hold three. The
" search for the next fence ends after 200,000 characters to keep a jump fast.
" The included languages bring sync rules of their own.
syntax sync clear
syntax sync minlines=50
" A lone `+` reads the line below it, so an edit there redraws it too.
syntax sync linebreaks=1
syntax sync match carveSync groupthere NONE /^/
" The same in a quote of up to three levels, to its end and 500 lines from one fence
" to the next. A code block around the quote wins, so its rules come after.
let s:eol = '\%(\n\|\%$\)'
" Vim allows ten `\{n,m}` groups in a pattern, so this is a short form of s:lead.
let s:mark = '\%(\%([-*.:]\|\w\+[.)]\|\[[^]]*\]:\=\)\%({[^}]*}\)\= \+\)*'
for s:depth in [3, 2, 1]
  let s:quote = '[ \t]*>' . repeat(' [ \t]*>', s:depth - 1)
  for [s:run, s:more] in [['```', ''], ['````', '`*']]
    let s:open = s:quote . ' [ \t]*' . s:mark . s:run . '`*[^`]*' . s:eol
    let s:bare = s:quote . '\%( [ \t]*\)\=' . s:run . s:more . '\s*' . s:eol
    let s:lines = '\%(\%(\%(' . s:open . '\|' . s:bare . '\)\@!' . s:quote . '\%( .*\)\=' . s:eol . '\)\{,500}\)\@>'
    let s:pairs = '\%(' . s:lines . s:bare . s:lines . s:bare . '\)\{,99}' . s:lines
    execute 'syntax region carveQuotedCodeBlock contained matchgroup=carveCodeFence start=/\%$x/'
          \ . ' end=/^' . s:quote . '\%( [ \t]*\)\=' . s:run . '`*\s*$/ end=/^\%(' . s:quote . '\%( \|$\)\)\@!/'
          \ . ' keepend contains=carveQuotePrefix,@NoSpell'
    execute 'syntax sync match carveSync groupthere carveQuotedCodeBlock /\%#=1^' . s:quote . '\%( .*\)\=\n\%(' . s:lines . '\%('
          \ . s:bare . s:pairs . '\%(' . s:bare . '\)\@!' . s:open
          \ . '\|\%(^' . s:quote . '\s*\n\)\@<!' . s:bare . s:pairs . '\%(' . s:quote . '\%( \|\_$\)\)\@!\)\)\@=/'
  endfor
endfor
unlet s:depth s:quote s:open s:lines s:eol s:mark
for [s:run, s:more] in [['```', ''], ['````', '`*']]
  let s:fence = '\%(\_.\{-,200000}' . s:run . '\%(^\s*' . s:lead . '*' . s:run . '\)\@99<=\%(`*[^`]*\_$\)\@=\)\@>'
  let s:is_bare = s:more . '\%(^\s*`\+\)\@99<=\s*\_$'
  let s:bare = s:fence . s:is_bare
  let s:pairs = '\%(' . s:bare . s:bare . '\)\{,99}'
  execute 'syntax region carveCodeBlock contained matchgroup=carveCodeFence start=/\%$x/'
        \ . ' end=/^\s*' . s:run . '`*\s*$/ contains=@NoSpell'
  execute 'syntax sync match carveSync groupthere carveCodeBlock /\%#=1^\%(.*\n' . s:bare . '\%('
        \ . s:pairs . s:fence . '\%(' . s:is_bare . '\)\@!'
        \ . '\|\%(\S\s*\n\s*`\+\s*\)\@99<=' . s:pairs . '\%(' . s:fence . '\)\@!\)\)\@=/'
endfor
unlet s:lead s:run s:more s:fence s:is_bare s:bare s:pairs
