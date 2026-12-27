#!/usr/bin/env bash
# Assert the section folds (g:carve_folding) and the list indent.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$here")"
vim_bin="${VIM_BIN:-vim}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fails=()
pass=0

# A `#` line opens a fold only when it is a heading: not inside a code block or
# a comment block, and not with seven or more `#`.
printf '%s\n' '# Title' '' 'text' '' '```bash' '## not a heading' '```' '' \
  '%%%' '### hidden heading' '%%%' '' '####### seven' '' '## Two' '' \
  '=== Three' '' '=# mixed' '' '```' '= code' '```' '' '= One' > "$work/fold.crv"
"$vim_bin" -Nu NONE -es \
  --cmd "set rtp^=$root" \
  --cmd 'let g:carve_folding = 1' \
  -c 'filetype plugin on' -c 'syntax on' \
  -c "edit $work/fold.crv" \
  -c "call writefile(map(range(1, line('$')), 'foldlevel(v:val)'), '$work/out')" \
  -c 'qa!' </dev/null >/dev/null 2>&1
got="$(tr '\n' ' ' < "$work/out")"
want='1 1 1 1 1 1 1 1 1 1 1 1 1 1 2 2 3 3 3 3 3 3 3 3 1 '
if [[ "$got" == "$want" ]]; then
  pass=$((pass + 1))
else
  fails+=("fold levels: got [$got], expected [$want]")
fi

# The line after a list item is indented under the item's text.
check_indent() {
  local name="$1" line="$2" want="$3"
  printf '%s\n\n' "$line" > "$work/ind.crv"
  "$vim_bin" -Nu NONE -es \
    --cmd "set rtp^=$root" \
    -c 'filetype indent on' \
    -c "edit $work/ind.crv" \
    -c "let v:lnum = 2 | call writefile([GetCarveIndent()], '$work/out')" \
    -c 'qa!' </dev/null >/dev/null 2>&1
  local got
  got="$(cat "$work/out")"
  if [[ "$got" == "$want" ]]; then
    pass=$((pass + 1))
  else
    fails+=("$name: indent $got, expected $want")
  fi
}
check_indent 'bullet' '- item' 2
check_indent 'decimal' '1. item' 3
check_indent 'bare dot' '. item' 2
check_indent 'letter' 'a.  item' 4
check_indent 'lowercase letter' 'a. item' 3
check_indent 'uppercase letter' 'A.  item' 4
check_indent 'uppercase letter needs two spaces' 'A. Smith' 0
check_indent 'roman dot' 'iv. item' 4
check_indent 'ten digits' '1234567890. item' 0
check_indent 'letters that are no numeral' 'iiii. item' 0
check_indent 'roman paren' 'iv) item' 4
check_indent 'glued attributes' '-{.c} item' 6
check_indent 'braced underline is no attribute' 'a.{_u_} item' 0
check_indent 'braces that are no attribute' '-{x^2} item' 0
check_indent 'attribute key with an underscore' '-{_k=1} item' 8
check_indent 'plus is not a bullet' '+ x' 0
check_indent 'spaced break is not a bullet' '- - -' 0
check_indent 'spaced star break is not a bullet' '* * *' 0

# Typed lines continue the item, both with `o` and with a split by <CR>.
check_edit() {
  local name="$1" keys="$2" before="$3" want="$4" tabs="${5:-expandtab}"
  printf '%s\n' "$before" > "$work/edit.crv"
  "$vim_bin" -Nu NONE -es \
    --cmd "set rtp^=$root" \
    -c 'filetype indent on' \
    -c "edit $work/edit.crv" -c "set $tabs" \
    -c "execute \"normal! $keys\"" -c 'wq' </dev/null >/dev/null 2>&1
  local got
  got="$(cat "$work/edit.crv")"
  if [[ "$got" == "$want" ]]; then
    pass=$((pass + 1))
  else
    fails+=("$name: got [$got], expected [$want]")
  fi
}
check_edit 'o below an item' 'onext' '- item' $'- item\n  next'
check_edit 'split inside an item' '0faa\<CR>' '- a b' $'- a\n  b'

# `=` moves no existing line: sibling items, a heading after a list, code and
# frontmatter keep their columns.
for doc in $'- a\n- b\n\n= Next' \
           $'```py\nif ok:\n    print(1)\n```' \
           $'---\ntags:\n  - a\n  - b\n---\n= After' \
           $'1. a\n   - b\n\n   text\n2. c' \
           $'> - a\n> - b\n\ntext'; do
  check_edit 'reindent' 'gg=G' "$doc" "$doc"
  check_edit 'visual reindent' 'ggVG=' "$doc" "$doc"
done
mixed=$'---\na:\n        - b\n---\n\n```make\nall:\n\techo\n\t    x\n```'
check_edit 'reindent keeps spaces' 'gg=G' "$mixed" "$mixed" noexpandtab
check_edit 'reindent keeps tabs' 'gg=G' "$mixed" "$mixed" expandtab

if ((${#fails[@]})); then
  printf 'fold/indent failures:\n'
  printf '  %s\n' "${fails[@]}"
  exit 1
fi
printf 'fold/indent tests: %d cases passed.\n' "$pass"
