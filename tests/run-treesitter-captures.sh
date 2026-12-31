#!/usr/bin/env bash
# What the BUNDLED tree-sitter queries capture, against the PINNED grammar.
#
# Every other check here is satisfied by a pin that is simply wrong: the query
# files are present, they match upstream byte for byte (tools/check-query-drift.sh
# compares against the same pinned release), and the Vim syntax assertions read
# syntax/carve.vim, which the tree-sitter half never touches. So a stale
# install_revision - the grammar Neovim users actually compile - was the one
# thing nothing could notice.
#
# It went unnoticed once already: `queries/carve/highlights.scm` captures the
# include parts by bare node name, so `@label:"two words"` painted only `"two`
# for as long as the pin predated the grammar fix, with every job green.
#
# An assertion is `row|column|capture|end-column|name`, resolved the way an
# editor resolves overlapping captures: the LAST capture starting at that
# position wins. `-` for the end column skips the span check, and `-` for the
# capture asserts that nothing colors that position.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$here")"
ts_cli="${TS_CLI:-npx --yes tree-sitter-cli@0.22.1}"
upstream="${CARVE_TREE_SITTER_DIR:-}"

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

# The tree-sitter CLI caches the built library by LANGUAGE NAME, keyed on the
# source mtime - two revisions of this grammar answer with whichever built
# first, and a checkout older than the cache is never recompiled. So the parser
# is copied into a scratch directory with fresh mtimes and the cache is a fresh
# XDG_CACHE_HOME per run. `src/parser.c` is committed upstream, so there is
# nothing to generate.
parser="$work/parsers/tree-sitter-carve"
mkdir -p "$parser"
cp -R "$upstream/src" "$parser/src"
for meta in grammar.js package.json tree-sitter.json; do
  [[ -f "$upstream/$meta" ]] && cp "$upstream/$meta" "$parser/$meta"
done
# The CLI reads --scope from a package.json; supply one if the checkout has none.
[[ -f "$parser/package.json" ]] || cat > "$parser/package.json" <<'JSON'
{"name": "tree-sitter-carve", "version": "0.0.0",
 "tree-sitter": [{"scope": "text.carve", "file-types": ["crv"]}]}
JSON
touch "$parser/src/"*.c
export XDG_CACHE_HOME="$work/cache"
mkdir -p "$work/config/tree-sitter"
printf '{"parser-directories": ["%s/parsers"]}\n' "$work" > "$work/config/tree-sitter/config.json"

# Captures that are not a color land on the same nodes the color patterns do.
not_a_color='^(spell|nospell|conceal|none)$'

run_case() {
  local name="$1" source="$2" row="$3" column="$4" want="$5" want_end="$6"
  printf '%s' "$source" > "$work/case.crv"
  local out
  if ! out="$($ts_cli query --config-path "$work/config/tree-sitter/config.json" \
      --scope text.carve --captures "$root/queries/carve/highlights.scm" \
      "$work/case.crv" 2>&1)"; then
    fails+=("$name: the query did not run"$'\n'"$out")
    return
  fi
  local got='-' got_end='-'
  while IFS='|' read -r capture srow scol erow ecol; do
    [[ "$srow" == "$row" && "$scol" == "$column" ]] || continue
    # A marker node that takes its line ending ends at column 0 of the next row.
    [[ "$erow" == "$row" || ( "$erow" == "$((row + 1))" && "$ecol" == 0 ) ]] || continue
    [[ "$capture" =~ $not_a_color ]] && continue
    # A capture named with a leading underscore is private: Neovim colors nothing.
    [[ "$capture" == _* ]] && continue
    got="$capture"
    got_end="$ecol"
  done < <(printf '%s\n' "$out" | sed -n \
    's/.*capture: [0-9]* - \([A-Za-z0-9_.]*\), start: (\([0-9]*\), \([0-9]*\)), end: (\([0-9]*\), \([0-9]*\)).*/\1|\2|\3|\4|\5/p')
  if [[ "$got" != "$want" ]]; then
    fails+=("$name: at $row:$column the winning capture is $got, expected $want")
    return
  fi
  if [[ "$want_end" != '-' && "$got_end" != "$want_end" ]]; then
    fails+=("$name: at $row:$column the $got capture ends at column $got_end, expected $want_end")
  fi
}

fails=()
checks=0

# A quoted option value is an `attribute_value` and holds spaces. The span is
# the whole point of these two: the short reading kept the `constant` name.
#
#   {{ part.crv @label:"two words" }}
#   0  3        12    18 19        30
run_case 'a double-quoted option value holding a space is one value' \
  '{{ part.crv @label:"two words" }}'$'\n' 0 19 constant 30
run_case 'a single-quoted option value holding a space is one value' \
  "{{ part.crv @label:'two words' }}"$'\n' 0 19 constant 30

# With a `#` inside the quotes the short reading did not paint a short value:
# `#tag"` is no `include_extra` either, so no directive parsed at all and both
# halves fell back to inline rules - a selector painted as a hashtag inside a
# construct the core leaves literal.
#
#   {{ part.crv @label:"a #tag" }}
#   0  3        12    18 19 22
run_case 'the option name of a directive with a quoted # is an option name' \
  '{{ part.crv @label:"a #tag" }}'$'\n' 0 12 variable.parameter -
run_case 'a # inside a quoted option value is not a tag' \
  '{{ part.crv @label:"a #tag" }}'$'\n' 0 22 - -

# A QUOTED RUN MAY HOLD THE `}}` PAIR, and the directive's closer is the first
# pair OUTSIDE one (markup-carve/carve#2013). syntax/carve.vim already reads it
# that way (vim-carve#40); this is the same line asserted on the tree-sitter
# half, so a pin that predates the ruling cannot stay green here.
#
#   {{ part.crv @label:"a }} b" }}
#   0  3        12    18 19     27 28
#
# The value row asserts its END, not only its name. Both readings paint a
# `constant` at column 19 and differ only in how far it reaches, so a name-only
# row would be green under either pin and pin nothing.
run_case 'a quoted option value may hold the }} pair' \
  '{{ part.crv @label:"a }} b" }}'$'\n' 0 19 constant 27
run_case 'the closer is the pair outside the quoted run' \
  '{{ part.crv @label:"a }} b" }}'$'\n' 0 28 punctuation.special 30

# The controls. A directive stands alone on its line (C2-B-156), and an
# unterminated quote makes the line text. The last one proves the tag rule still
# reaches a real tag: dropping it would pass the row above on its own.
run_case 'control: a directive with text behind it is text' \
  '{{ part.crv @label:"a b" }} tail'$'\n' 0 0 - -
run_case 'control: an unterminated quote makes the directive text' \
  '{{ part.crv @label:"two words }}'$'\n' 0 0 - -
run_case 'control: a tag outside a directive is still a tag' \
  'see #intro here'$'\n' 0 4 tag -

# tree-sitter-carve 0.1.11 captures the `+` as an operator (#577) and reads a
# quoted item's `+` at its content column as a marker (#584). The old pin fails
# the second row: it parsed that `+` as paragraph text.
#
# C2-B-240 now makes a column-zero `+` attach here; quoted `+` below
# remains text at this content column.
run_case 'the column-zero continuation marker is colored' \
  $'- a\n+\n> q\n' 1 0 punctuation.special -
run_case 'a quoted item does not attach the block after its +' \
  $'> - > a\n>   +\n>   b\n' 1 4 - -

# The next carve release's readings (tree-sitter-carve#639). The 0.1.13 pin
# reads `* * *` as list markers, `A. Smith` as a list and an unclosed `---` as
# a thematic break.
#
# In 0.2 a spaced star run is list markers, not a break (U-045), and a list
# marker under paragraph text is text (U-012).
run_case 'a spaced star run under text is text in 0.2' \
  $'a\n* * *\n' 1 0 - -
run_case 'a letter marker with one space is no list marker' \
  $'A. Smith wrote\n' 0 0 - -
run_case 'a letter marker with two spaces is a list marker' \
  $'a.  item\n' 0 0 markup.list -
run_case 'an unclosed first-line --- is frontmatter' \
  $'---\ntitle: t\n\nx\n' 0 0 punctuation.delimiter -
# Carve 0.2 shapes against the 0.2 grammar: `=` headings (C2-B-151), a tilde
# run that opens no fence (U-116), and a bare `_v_` that is text (U-065).
run_case 'an = heading is a level-1 heading' \
  $'= Title\n' 0 0 markup.heading.1 -
run_case 'a tilde run is no code fence' \
  $'~~~\nx\n~~~\n' 0 0 - -
run_case 'a braced underline opens with a delimiter' \
  $'a {_u_} _v_\n' 0 2 punctuation.delimiter 4
run_case 'a bare underline is text' \
  $'a {_u_} _v_\n' 0 8 - -
# Shapes tree-sitter-carve learned after 333ae69: snippets (C2-B-236,
# C2-I-128), the leaf extension line (C2-B-238, markup-carve/carve#7274) and a
# div name glued to its fence (C2-B-119, markup-carve/carve#7271).
run_case 'a snippet definition name is a variable' \
  $'{$ver}: 0.2.0\n' 0 2 variable -
run_case 'a snippet use name is a variable' \
  $'Use {{ $ver }}.\n' 0 8 variable -
run_case 'a leaf extension marker' \
  $'::youtube[abc]{width=640}\n' 0 0 punctuation.special 2
run_case 'a leaf extension name' \
  $'::youtube[abc]{width=640}\n' 0 2 function.macro 9
run_case 'a leaf extension label' \
  $'::youtube[abc]{width=640}\n' 0 10 string 13
run_case 'a leaf line with text behind it is prose' \
  $'::a[x] y\n' 0 0 - -
run_case 'a glued div name is the div type' \
  $':::note\nx\n:::\n' 0 3 type 7

# `{table}` turns a csv or tsv fence or code include into a table (C2-N-045,
# C2-B-255), above the block or on the fence opener; elsewhere it is a plain key.
run_case 'a table key above a csv fence' \
  $'{table}\n```csv\na,b\n```\n' 0 1 attribute.builtin 6
run_case 'a table key above a csv include' \
  $'{table}\n{{ d.csv @code:csv }}\n' 0 1 attribute.builtin 6
run_case 'a table key above an include with a quoted language' \
  $'{table}\n{{ d.csv @code:"csv" }}\n' 0 1 attribute.builtin 6
run_case 'a table key above a quoted csv include' \
  $'> {table}\n> {{ d.csv @code:csv }}\n' 0 3 attribute.builtin 8
run_case 'a table key above a plain include' \
  $'{table}\n{{ d.csv }}\n' 0 1 property 6
run_case 'a table key on a csv fence opener' \
  $'```csv {table}\na,b\n```\n' 0 8 attribute.builtin 13
run_case 'a table key on another fence opener' \
  $'```js {table}\nx\n```\n' 0 7 property 12

# Nodes of tree-sitter-carve 0.2.3; an older pin rejects the whole query.
run_case 'a (tm) sign' $'a (tm) b\n' 0 2 string.special 6
run_case 'a +- sign' $'1 +- 2\n' 0 2 string.special 4
run_case 'a row attribute class' $'| a |{.r #i}\n' 0 6 type 8
run_case 'a row attribute id' $'| a |{.r #i}\n' 0 9 tag 11
run_case 'an attribute class behind strong text' $'*s*{.a}\n' 0 4 type 6
run_case 'an attribute class behind a link' $'[l](u){.a}\n' 0 7 type 9
checks=39

if ((${#fails[@]})); then
  printf 'tree-sitter capture failures:\n'
  printf '  %s\n' "${fails[@]}"
  printf '\n%d of %d assertions failed.\n' "${#fails[@]}" "$checks"
  exit 1
fi
printf 'tree-sitter captures: %d assertion(s) passed against the pinned grammar.\n' "$checks"
