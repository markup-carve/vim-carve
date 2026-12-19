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

# Writes the carve captures at PROBE_ROW/PROBE_COL to $PROBE_OUT, one line,
# space separated, or `ERR: <message>` when evaluating the query fails.
cat > "$work/probe.lua" <<'LUA'
vim.treesitter.get_parser(0):parse(true)
local row, col = tonumber(vim.env.PROBE_ROW), tonumber(vim.env.PROBE_COL)
local ok, caps = pcall(vim.treesitter.get_captures_at_pos, 0, row, col)
local line
if ok then
  local names = {}
  for _, c in ipairs(caps) do
    if c.lang == 'carve' then
      table.insert(names, c.capture)
    end
  end
  line = table.concat(names, ' ')
else
  line = 'ERR: ' .. tostring(caps):gsub('\n', ' ')
end
local f = assert(io.open(vim.env.PROBE_OUT, 'w'))
f:write(line, '\n')
f:close()
LUA

version="$("$nvim_bin" --version | head -n1)"

pass=0
fails=()

# probe SOURCE ROW COL: sets $got to the captures at that position.
probe() {
  printf '%s' "$1" > "$work/case.crv"
  rm -f "$work/out"
  local status=0
  PROBE_OUT="$work/out" PROBE_ROW="$2" PROBE_COL="$3" timeout 60 "$nvim_bin" --clean \
    -u "$work/init.lua" --headless "$work/case.crv" -c "luafile $work/probe.lua" \
    -c 'qa!' > "$work/log" 2>&1 || status=$?
  if ((status != 0)) || [[ ! -f "$work/out" ]]; then
    got="ERR: nvim exited with $status: $(cat "$work/log")"
    return
  fi
  got="$(cat "$work/out")"
}

# run_case NAME SOURCE ROW COL MODE CAPTURE
#   MODE has:   CAPTURE is among the captures at ROW/COL
#   MODE lacks: CAPTURE is not
#   MODE level: CAPTURE (markup.heading.N) is the only heading level there
run_case() {
  local name="$1" source="$2" row="$3" col="$4" mode="$5" want="$6"
  probe "$source" "$row" "$col"
  if [[ "$got" == ERR:* ]]; then
    fails+=("$name: $got")
    return
  fi
  local padded=" $got "
  case "$mode" in
    has)
      [[ "$padded" == *" $want "* ]] || { fails+=("$name: captures [$got] lack $want"); return; } ;;
    lacks)
      [[ "$padded" != *" $want "* ]] || { fails+=("$name: captures [$got] include $want"); return; } ;;
    level)
      local levels
      levels="$(tr ' ' '\n' <<< "$got" | grep -E '^markup\.heading\.[0-9]$' | sort -u | tr '\n' ' ')"
      [[ "$levels" == "$want " ]] || { fails+=("$name: heading levels [$levels] in [$got], expected $want"); return; } ;;
  esac
  pass=$((pass + 1))
}

for level in 1 2 3 4 5 6; do
  hashes="$(printf '#%.0s' $(seq "$level"))"
  equals="$(printf '=%.0s' $(seq "$level"))"
  run_case "a $hashes heading is level $level" "$hashes Title"$'\n' 0 0 level "markup.heading.$level"
  run_case "an $equals heading is level $level" "$equals Title"$'\n' 0 0 level "markup.heading.$level"
done

# A native header cell is `|=`; the row under it holds data cells.
table=$'|= Name |= Qty |\n| Apples | 3 |\n'
run_case 'a |= header cell is a heading' "$table" 0 3 has markup.heading
run_case 'the second |= header cell is a heading' "$table" 0 10 has markup.heading
run_case 'the = of a header cell is an operator' "$table" 0 1 has operator
run_case 'a data cell under a header row is no heading' "$table" 1 3 lacks markup.heading
run_case 'the second data cell is no heading' "$table" 1 11 lacks markup.heading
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

if ((${#fails[@]})); then
  printf 'nvim highlight capture failures (%s):\n' "$version"
  printf '  %s\n' "${fails[@]}"
  exit 1
fi
printf 'nvim highlight captures: %d assertion(s) passed on %s.\n' "$pass" "$version"
