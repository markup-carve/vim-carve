#!/usr/bin/env bash
# What the bundled highlights.scm captures inside a real Neovim, against the
# pinned grammar.
#
# run-treesitter-captures.sh reads the same query through the tree-sitter CLI,
# whose #match? is a Rust regex. Neovim compiles #match? as a very-magic Vim
# regex instead, where a bare `=` is a quantifier: `^(##|==) +$` raised
# "E866: (NFA regexp) Misplaced =" while iterating the captures of any heading,
# and `^=` matched every table cell. Only Neovim itself can see that.
#
# Requires Neovim and a C compiler. Skips (exit 0) without Neovim. NVIM_BIN
# picks another binary, so the same assertions run on several releases.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$here")"
nvim_bin="${NVIM_BIN:-nvim}"
cc="${CC:-cc}"
upstream="${CARVE_TREE_SITTER_DIR:-}"

if ! command -v "$nvim_bin" > /dev/null 2>&1; then
  echo "SKIP: nvim not installed"
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [[ -z "$upstream" ]]; then
  rev="$(sed -n "s/.*install_revision = '\([^']\{1,\}\)'.*/\1/p" "$root/lua/carve/init.lua" | head -n1)"
  if [[ -z "$rev" ]]; then
    echo "Could not extract a pinned release from lua/carve/init.lua's install_revision" >&2
    exit 1
  fi
  git clone --quiet https://github.com/markup-carve/tree-sitter-carve "$work/ts"
  git -C "$work/ts" checkout --quiet "$rev"
  location="$(sed -n "s/.*install_location = '\([^']*\)'.*/\1/p" "$root/lua/carve/init.lua" | head -n1)"
  upstream="$work/ts${location:+/$location}"
fi

mkdir -p "$work/rt/parser"
(cd "$upstream" && "$cc" -o "$work/rt/parser/carve.so" -I./src src/parser.c src/scanner.c \
  -Os -std=c11 -shared -fPIC -w)

cat > "$work/init.lua" <<LUA
vim.opt.runtimepath:prepend('$work/rt')
vim.opt.runtimepath:prepend('$root')
vim.cmd('filetype plugin indent on')
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'carve',
  callback = function(args) vim.treesitter.start(args.buf, 'carve') end,
})
LUA

# Every case runs in ONE Neovim: compiling highlights.scm takes Neovim 0.9
# tens of seconds, so a process per case would take most of an hour.
# $work/cases lists `index row column` per line, the source is case<index>.crv;
# the probe writes `index<TAB>captures` per line, or `index<TAB>ERR: message`
# when evaluating the query fails.
cat > "$work/probe.lua" <<'LUA'
local out = {}
for line in io.lines(vim.env.PROBE_DIR .. '/cases') do
  local index, row, col = line:match('^(%d+) (%d+) (%d+)$')
  vim.cmd('silent edit! ' .. vim.env.PROBE_DIR .. '/case' .. index .. '.crv')
  local ok, caps = pcall(function()
    vim.treesitter.get_parser(0):parse(true)
    return vim.treesitter.get_captures_at_pos(0, tonumber(row), tonumber(col))
  end)
  local text
  if ok then
    local names = {}
    for _, c in ipairs(caps) do
      if c.lang == 'carve' then
        table.insert(names, c.capture)
      end
    end
    text = table.concat(names, ' ')
  else
    text = 'ERR: ' .. tostring(caps):gsub('\n', ' ')
  end
  table.insert(out, index .. '\t' .. text)
end
local f = assert(io.open(vim.env.PROBE_DIR .. '/out', 'w'))
f:write(table.concat(out, '\n'), '\n')
f:close()
LUA

version="$("$nvim_bin" --version | head -n1)"

names=()
modes=()
wants=()
: > "$work/cases"

# run_case NAME SOURCE ROW COL MODE CAPTURE
#   MODE has:   CAPTURE is among the captures at ROW/COL
#   MODE lacks: CAPTURE is not
#   MODE level: CAPTURE (markup.heading.N) is the only heading level there
run_case() {
  local index="${#names[@]}"
  names+=("$1")
  modes+=("$5")
  wants+=("$6")
  printf '%s' "$2" > "$work/case$index.crv"
  printf '%s %s %s\n' "$index" "$3" "$4" >> "$work/cases"
}

for level in 1 2 3 4 5 6; do
  hashes="$(printf '#%.0s' $(seq "$level"))"
  equals="$(printf '=%.0s' $(seq "$level"))"
  run_case "a $hashes heading is level $level" "$hashes Title"$'\n' 0 0 level "markup.heading.$level"
  run_case "an $equals heading is level $level" "$equals Title"$'\n' 0 0 level "markup.heading.$level"
  run_case "an indented $hashes heading is level $level" "  $hashes Title"$'\n' 0 2 level "markup.heading.$level"
done

run_case 'a tab-indented heading has its level' $'\t== Title\n' 0 1 level markup.heading.2

# A native header cell is `|=`; the row under it holds data cells.
table=$'|= Name |= Qty |\n| Apples | 3 |\n'
run_case 'a |= header cell is a heading' "$table" 0 3 has markup.heading
run_case 'the second |= header cell is a heading' "$table" 0 10 has markup.heading
run_case 'the = of a header cell is an operator' "$table" 0 1 has operator
run_case 'a data cell under a header row is no heading' "$table" 1 3 lacks markup.heading
run_case 'the second data cell is no heading' "$table" 1 11 lacks markup.heading
formula=$'| a |=SUM(A1)|\n'
run_case 'a cell that starts with a formula is no heading' "$formula" 0 8 lacks markup.heading
run_case 'the = of a formula is no operator' "$formula" 0 5 lacks operator
run_case 'a header cell with attributes is a heading' $'|= a |={.x} b |\n' 0 12 has markup.heading
run_case 'a lone data row is no heading' $'| Apples |\n' 0 3 lacks markup.heading

# The attribute run that ends a fence or div opener (C2-B-254).
fence=$'``` js {.x #i k=v}\nlet a\n```\n'
run_case 'the fence language is an attribute' "$fence" 0 4 has attribute
run_case 'the fence opener attribute brace is a bracket' "$fence" 0 7 has punctuation.bracket
run_case 'a fence opener class is a type' "$fence" 0 8 has type
run_case 'a fence opener id is a tag' "$fence" 0 11 has tag
run_case 'a fence opener key is a property' "$fence" 0 14 has property
run_case 'a fence opener value is a string' "$fence" 0 16 has string
run_case 'the fence opener closing brace is a bracket' "$fence" 0 17 has punctuation.bracket
div=$'::: note {.y}\nbody\n:::\n'
run_case 'the div type word is a type' "$div" 0 4 has type
run_case 'the div opener attribute brace is a bracket' "$div" 0 9 has punctuation.bracket
run_case 'a div opener class is a type' "$div" 0 10 has type
run_case 'the div opener closing brace is a bracket' "$div" 0 12 has punctuation.bracket

# Smart-punctuation arrows go through the one other #match? with `=` in it.
run_case 'a <== arrow is smart punctuation' $'a <== b\n' 0 2 has string.special

# Nodes of tree-sitter-carve 0.2.3: signs, row attributes (C2-B-167) and an
# attribute block behind any inline element.
run_case 'a (tm) sign is smart punctuation' $'a (tm) b\n' 0 2 has string.special
run_case 'a +- sign is smart punctuation' $'1 +- 2\n' 0 2 has string.special
run_case 'a +- next to another sign is text' $'1 +-- 2\n' 0 2 lacks string.special
row=$'| a |{.r #i}\n'
run_case 'the row attribute brace is a bracket' "$row" 0 5 has punctuation.bracket
run_case 'a row class is a type' "$row" 0 6 has type
run_case 'a row id is a tag' "$row" 0 9 has tag
run_case 'the row attribute closing brace is a bracket' "$row" 0 11 has punctuation.bracket
run_case 'a class behind strong text is a type' $'*s*{.a}\n' 0 4 has type
run_case 'a class behind strong text is not strong' $'*s*{.a}\n' 0 4 lacks markup.strong
run_case 'a class behind a link is a type' $'[l](u){.a}\n' 0 7 has type
run_case 'a class behind an image is a type' $'![i](u){.a}\n' 0 8 has type
run_case 'a class behind a code span is a type' $'`c`{.a}\n' 0 4 has type
run_case 'a class behind a mention is text' $'@me{.a}\n' 0 4 lacks type
run_case 'the = of a continuation cell is no operator' $'| a | b |\n+ |= c | d |\n' 1 3 lacks operator

status=0
PROBE_DIR="$work" timeout 600 "$nvim_bin" --clean -u "$work/init.lua" --headless \
  -c "luafile $work/probe.lua" -c 'qa!' > "$work/log" 2>&1 || status=$?
if ((status != 0)) || [[ ! -f "$work/out" ]]; then
  printf 'nvim exited with %s (%s):\n%s\n' "$status" "$version" "$(cat "$work/log")"
  exit 1
fi

pass=0
fails=()
while IFS=$'\t' read -r index got; do
  name="${names[$index]}" mode="${modes[$index]}" want="${wants[$index]}"
  if [[ "$got" == ERR:* ]]; then
    fails+=("$name: $got")
    continue
  fi
  padded=" $got "
  case "$mode" in
    has)
      [[ "$padded" == *" $want "* ]] || { fails+=("$name: captures [$got] lack $want"); continue; } ;;
    lacks)
      [[ "$padded" != *" $want "* ]] || { fails+=("$name: captures [$got] include $want"); continue; } ;;
    level)
      levels="$(tr ' ' '\n' <<< "$got" | grep -E '^markup\.heading\.[0-9]$' | sort -u | tr '\n' ' ' || true)"
      [[ "$levels" == "$want " ]] || { fails+=("$name: heading levels [$levels] in [$got], expected $want"); continue; } ;;
  esac
  pass=$((pass + 1))
done < "$work/out"
if ((pass + ${#fails[@]} != ${#names[@]})); then
  fails+=("the probe answered $((pass + ${#fails[@]})) of ${#names[@]} cases")
fi

# The parser-age check in lua/carve/init.lua probes one node type. It must be a
# node the bundled highlights name, and the pinned parser must pass it.
required="$(sed -n "s/^M.required_node = '\([a-z_]*\)'.*/\1/p" "$root/lua/carve/init.lua")"
if ! grep -q "($required" "$root/queries/carve/highlights.scm"; then
  fails+=("lua/carve/init.lua required_node '$required' is not named in highlights.scm")
fi
check="$("$nvim_bin" --clean -u "$work/init.lua" --headless \
  -c "lua io.stdout:write(tostring(require('carve').check_parser()))" \
  -c 'qa!' 2>&1 || true)"
if [[ "$check" == true ]]; then
  pass=$((pass + 1))
else
  fails+=("check_parser rejects the pinned parser: $check")
fi

if ((${#fails[@]})); then
  printf 'nvim highlight capture failures (%s):\n' "$version"
  printf '  %s\n' "${fails[@]}"
  exit 1
fi
printf 'nvim highlight captures: %d assertion(s) passed on %s.\n' "$pass" "$version"
