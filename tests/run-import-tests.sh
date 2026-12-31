#!/usr/bin/env bash
# lua/carve/import.lua against a stub `carve` CLI. Skips when nvim is absent.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v nvim > /dev/null 2>&1; then
  echo "SKIP: nvim not installed"
  exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

# Carve 0.2 renamed `migrate --from` to `import --from` (C2-T-007, C2-T-033);
# the stub echoes the arguments it was called with.
cat > "${WORK}/ok" <<'STUB'
#!/bin/sh
echo "$1 $2 $3"
echo '*bold*'
STUB
cat > "${WORK}/bad" <<'STUB'
#!/bin/sh
echo 'carve import: cannot read' >&2
exit 2
STUB
# carve-js 0.1.7 run through a .bin symlink exits 0 and prints nothing.
cat > "${WORK}/empty" <<'STUB'
#!/bin/sh
exit 0
STUB
cat > "${WORK}/argv" <<'STUB'
#!/bin/sh
echo "$# [$4]"
STUB
chmod +x "${WORK}/ok" "${WORK}/bad" "${WORK}/empty" "${WORK}/argv"
printf '# notes\n' > "${WORK}/my notes.md"
printf '[b]x[/b]\n' > "${WORK}/post.bbcode"
printf '**bold**\n' > "${WORK}/doc.md"
printf '<p>x</p>\n' > "${WORK}/page.html"
printf 'old\n' > "${WORK}/page.crv"

PROBE="${WORK}/probe.lua"
cat > "${PROBE}" <<LUA
local import = require('carve.import')
local function read(p) local f = assert(io.open(p)); local s = f:read('a'); f:close(); return s end
local notes = {}
vim.notify = function(msg) table.insert(notes, msg) end

assert(import.target_for('/a/b/readme.md') == '/a/b/readme.crv')
assert(import.target_for('/a/page.v2.html') == '/a/page.v2.crv')
assert(import.format_for('x.MD') == 'gfm')
assert(import.format_for('x.htm') == 'html')
assert(import.format_for('x.djot') == 'djot')
assert(import.format_for('x.bbcode') == 'bbcode')
assert(import.format_for('x.txt') == nil)
assert(import.format_for('Makefile') == nil)

vim.g.carve_command = '${WORK}/ok'
local target = import.import('${WORK}/doc.md')
assert(target == '${WORK}/doc.crv', 'target: ' .. tostring(target))
assert(read(target) == 'import --from gfm\n*bold*\n', 'content: ' .. read(target))
assert(vim.api.nvim_buf_get_name(0) == target, 'the result was not opened')

vim.fn.confirm = function() return 2 end
local declined = import.import('${WORK}/page.html')
assert(declined == nil and read('${WORK}/page.crv') == 'old\n', 'declined overwrite still wrote')

vim.fn.confirm = function() return 1 end
assert(import.import('${WORK}/page.html') == '${WORK}/page.crv')
assert(read('${WORK}/page.crv') == 'import --from html\n*bold*\n')

vim.g.carve_command = { '${WORK}/bad' }
local failed, reason = import.import('${WORK}/doc.md', { force = true, open = false })
assert(failed == nil and reason:match('exit 2') and reason:match('cannot read'), tostring(reason))
assert(#notes > 0, 'the CLI error was not reported')
assert(read('${WORK}/doc.crv') == 'import --from gfm\n*bold*\n', 'a failed run clobbered the target')

vim.g.carve_command = '${WORK}/argv'
assert(import.import('${WORK}/my notes.md', { open = false }) == '${WORK}/my notes.crv')
assert(read('${WORK}/my notes.crv') == '4 [${WORK}/my notes.md]\n', read('${WORK}/my notes.crv'))

vim.g.carve_command = '${WORK}/empty'
failed, reason = import.import('${WORK}/post.bbcode', { open = false })
assert(failed == nil and reason:match('no output'), tostring(reason))
assert(vim.fn.filereadable('${WORK}/post.crv') == 0, 'an empty conversion was written')

vim.g.carve_command = '${WORK}/ok'
vim.cmd('edit ${WORK}/post.bbcode')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { '[i]unsaved[/i]' })
failed, reason = import.import(nil, { open = false })
assert(failed == nil and reason:match('unsaved'), tostring(reason))
assert(vim.fn.filereadable('${WORK}/post.crv') == 0, 'converted the file on disk, not the edited buffer')
vim.cmd('bwipeout!')

vim.cmd('edit ${WORK}/post.crv')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'typed, never written' })
failed, reason = import.import('${WORK}/post.bbcode', { force = true, open = false })
assert(failed == nil and reason:match('unsaved'), tostring(reason))
assert(vim.api.nvim_buf_get_lines(0, 0, -1, false)[1] == 'typed, never written', 'unsaved target edits were discarded')
vim.cmd('bwipeout!')

vim.o.hidden = false
vim.cmd('enew')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'scratch' })
notes = {}
assert(import.import('${WORK}/doc.md', { force = true }) == '${WORK}/doc.crv')
assert(#notes == 1 and notes[1]:match('written'), 'no note that the result could not be opened')
vim.cmd('bwipeout!')
vim.o.hidden = true

vim.g.carve_command = '${WORK}/no-such-carve'
failed, reason = import.import('${WORK}/post.bbcode', { open = false })
assert(failed == nil and reason:match('not found'), tostring(reason))
assert(vim.fn.filereadable('${WORK}/post.crv') == 0, 'a missing CLI still wrote a file')

-- Only the target is written: a file that has the temporary name survives.
vim.g.carve_command = '${WORK}/ok'
for _, name in ipairs({ 'doc.crv.carveimport', 'doc.crv.carveimport1' }) do
  local f = assert(io.open('${WORK}/' .. name, 'w'))
  f:write('unrelated work')
  f:close()
end
assert(import.import('${WORK}/doc.md', { force = true, open = false }) == '${WORK}/doc.crv')
assert(read('${WORK}/doc.crv.carveimport') == 'unrelated work', 'an unrelated file was overwritten')
assert(read('${WORK}/doc.crv.carveimport1') == 'unrelated work', 'an unrelated file was overwritten')
assert(vim.fn.filereadable('${WORK}/doc.crv.carveimport2') == 0, 'the temporary file was left behind')

-- An unsaved buffer whose name only contains the target's name is unrelated.
vim.cmd('edit ${WORK}/fresh.crv.bak')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved' })
local bak = vim.api.nvim_get_current_buf()
os.rename('${WORK}/page.html', '${WORK}/fresh.html')
target, reason = import.import('${WORK}/fresh.html')
assert(target == '${WORK}/fresh.crv', tostring(reason))
assert(vim.api.nvim_buf_get_lines(bak, 0, -1, false)[1] == 'unsaved', 'an unrelated buffer was reloaded')

-- The same file under another path, by a linked folder or a hard link, is not.
vim.loop.fs_symlink('${WORK}', '${WORK}/alias')
vim.cmd('edit ${WORK}/linked.crv')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'typed' })
os.rename('${WORK}/fresh.html', '${WORK}/linked.html')
failed, reason = import.import('${WORK}/alias/linked.html', { force = true })
assert(failed == nil and reason:match('unsaved'), tostring(reason))
vim.cmd('bwipeout!')
vim.loop.fs_link('${WORK}/linked.html', '${WORK}/hard.html')
vim.cmd('edit ${WORK}/hard.html')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'typed' })
failed, reason = import.import('${WORK}/linked.html', { force = true, open = false })
assert(failed == nil and reason:match('unsaved'), tostring(reason))
vim.cmd('bwipeout!')

-- A buffer opened through a file link follows its file when that is replaced.
vim.loop.fs_symlink('${WORK}/doc.crv', '${WORK}/link.crv')
vim.cmd('%bwipeout!')
vim.o.swapfile = false
vim.cmd('edit ${WORK}/link.crv')
local link = vim.api.nvim_get_current_buf()
vim.g.carve_command = '${WORK}/argv'
assert(import.import('${WORK}/doc.md', { force = true }) == '${WORK}/doc.crv')
assert(vim.api.nvim_buf_get_lines(link, 0, 1, false)[1]:match('^4 '), 'the linked buffer kept the old text')
vim.g.carve_command = '${WORK}/ok'
vim.loop.fs_symlink('${WORK}/late.crv', '${WORK}/early.crv')
vim.cmd('edit ${WORK}/early.crv')
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'typed' })
local early = vim.api.nvim_get_current_buf()
os.rename('${WORK}/linked.html', '${WORK}/late.html')
import.import('${WORK}/late.html', { force = true })
assert(vim.api.nvim_buf_get_lines(early, 0, 1, false)[1] == 'typed', 'unsaved edits were discarded')

assert(vim.fn.exists(':CarveImport') == 2, ':CarveImport is not defined')

-- Every way to name a file takes special characters literally.
vim.cmd('silent %bwipeout!')
vim.g.carve_command = '${WORK}/argv'
local tick = string.char(96)
local dir = '${WORK}/names'
vim.fn.mkdir(dir .. '/sub dir', 'p')
vim.cmd('cd ' .. dir)
local names = {
  tick .. 'touch MARKER' .. tick .. '.md', '\$(touch MARKER).md', 'a;touch MARKER;.md', "it's \"q\".md",
  '%.md', '#.md', '!.md', 'a!b%c#d.md', 'two  words.md', '-o.md', '+x.md', '~t.md', '\$HOME.md', '*.md', '[a].md', '{a,b}.md',
  'a|b.md', 'sub dir/' .. tick .. 'touch MARKER' .. tick .. '.md', 'back\\\\slash.md',
}
local function clean(name)
  assert(vim.fn.filereadable('MARKER') == 0, 'the name was run: ' .. name)
  assert(vim.fn.filereadable('sub dir/MARKER') == 0, 'the name was run: ' .. name)
end
for _, name in ipairs(names) do
  local f = assert(io.open(dir .. '/' .. name, 'w'))
  f:write('x\n')
  f:close()
end
for _, name in ipairs(names) do
  local crv = dir .. '/' .. name:gsub('md\$', 'crv')
  local want = '4 [' .. dir .. '/' .. name .. ']\n'
  local function check(how)
    clean(how .. ' ' .. name)
    assert(vim.fn.filereadable(crv) == 1, how .. ': not written: ' .. name .. ' ' .. (notes[#notes] or ''))
    assert(read(crv) == want, how .. ': ' .. read(crv))
    assert(vim.api.nvim_buf_get_name(0) == crv, how .. ': opened ' .. vim.api.nvim_buf_get_name(0))
    os.remove(crv)
    vim.cmd('silent %bwipeout!')
  end
  vim.cmd('CarveImport! ' .. name)
  check('typed')
  vim.cmd('CarveImport! ' .. dir .. '/' .. name)
  check('typed with its folder')
  -- Complete from all but the last three characters.
  local lead = name:sub(1, -4)
  local list = vim.fn.getcompletion('CarveImport! ' .. lead, 'cmdline')
  clean('completed ' .. name)
  local tail = lead:match('%S*\$')
  assert(vim.tbl_contains(list, tail .. '.md'), 'completion of ' .. lead .. ': ' .. vim.inspect(list))
  import.import(name, { force = true })
  check('from Lua')
  vim.cmd('edit ' .. vim.fn.fnameescape(dir .. '/' .. name))
  vim.cmd('CarveImport!')
  check('current buffer')
end
-- A name escaped the way the command line does it, and the home folder.
vim.cmd('CarveImport! two\\\\ \\\\ words.md')
assert(read(dir .. '/two  words.crv') == '4 [' .. dir .. '/two  words.md]\n')
vim.env.HOME = dir
vim.cmd('CarveImport! ~/%.md')
assert(read(dir .. '/%.crv') == '4 [' .. dir .. '/%.md]\n')
assert(vim.deep_equal(vim.fn.getcompletion('CarveImport ~/sub', 'cmdline'), { '~/sub dir/' }))
assert(vim.deep_equal(vim.fn.getcompletion('CarveImport sub\\\\ dir/' .. tick, 'cmdline'), { 'sub dir/' .. names[1] }))
for _, name in ipairs({ 'sub dir/my file.md', 'CarveImport file.md', 'file.md' }) do
  assert(io.open(dir .. '/' .. name, 'w')):close()
end
assert(vim.deep_equal(vim.fn.getcompletion('CarveImport sub dir/my\\\\ f', 'cmdline'), { 'dir/my file.md' }))
assert(vim.deep_equal(vim.fn.getcompletion('CarveImport CarveImport\\\\ f', 'cmdline'), { 'CarveImport file.md' }))
-- A name that starts with a space must not become the one without it.
for _, name in ipairs({ ' book.md', 'book.md' }) do
  assert(io.open(dir .. '/' .. name, 'w')):close()
end
local all = vim.fn.getcompletion('CarveImport ', 'cmdline')
assert(vim.tbl_contains(all, './ book.md') and not vim.tbl_contains(all, ' book.md'), vim.inspect(all))
vim.g.carve_command = '${WORK}/ok'
vim.cmd('CarveImport! ./ book.md')
assert(vim.fn.filereadable(dir .. '/ book.crv') == 1 and vim.fn.filereadable(dir .. '/book.crv') == 0)
print('import tests ok')
LUA

cd "${HERE}"
nvim --headless --clean --cmd "set runtimepath^=${HERE}" --cmd 'runtime plugin/carve.lua' \
  -c "luafile ${PROBE}" -c 'qa!' 2>&1 | tee "${WORK}/out"
grep -q 'import tests ok' "${WORK}/out"
