-- :CarveImport - convert Markdown, HTML, Djot or BBCode to a sibling .crv
-- file with `carve import`, then open it.

local M = {}
local uv = vim.uv or vim.loop

M.formats = {
  -- Plain `markdown` has no tables, task lists or footnotes.
  md = 'gfm',
  markdown = 'gfm',
  mdown = 'gfm',
  html = 'html',
  htm = 'html',
  djot = 'djot',
  dj = 'djot',
  bbcode = 'bbcode',
  bb = 'bbcode',
}

function M.format_for(path)
  local ext = path:match('%.([^./\\]+)$')
  return ext and M.formats[ext:lower()] or nil
end

function M.target_for(path)
  local stem = path:match('^(.*)%.[^./\\]+$') or path
  return stem .. '.crv'
end

-- The absolute path of a file name. Only a leading `~/` is expanded.
local function absolute(name)
  if name:sub(1, 2) == '~/' then
    name = vim.fn.expand('~') .. name:sub(2)
  elseif name:sub(1, 1) == '~' then
    name = vim.fn.getcwd() .. '/' .. name
  end
  return vim.fn.fnamemodify(name, ':p')
end

local function unescape(name)
  return (name:gsub('\\(.)', '%1'))
end

-- The file named in the argument of :CarveImport. A name escaped for the command
-- line (`my\ notes.md`) is found when no file has the name as typed.
function M.typed(name)
  local plain = absolute(unescape(name))
  if vim.fn.filereadable(absolute(name)) ~= 1 and vim.fn.filereadable(plain) == 1 then
    return plain
  end
  return absolute(name)
end

-- The paths that start with `typed`, folders with a slash behind them.
local function matches(typed)
  -- On Windows a backslash separates folders, elsewhere it is part of the name.
  local split = vim.fn.has('win32') == 1 and '^(.*[/\\])([^/\\]*)$' or '^(.*/)([^/]*)$'
  local dir, base = typed:match(split)
  dir, base = dir or '', base or typed
  local found = {}
  local handle = uv.fs_scandir(dir == '' and '.' or absolute(dir))
  while handle do
    local name = uv.fs_scandir_next(handle)
    if not name then
      break
    end
    if vim.startswith(name, base) and (base ~= '' or name:sub(1, 1) ~= '.') then
      local stat = uv.fs_stat(absolute(dir .. name))
      table.insert(found, dir .. name .. (stat and stat.type == 'directory' and '/' or ''))
    end
  end
  table.sort(found)
  return found
end

-- Completion for :CarveImport. Neovim's own file completion expands special
-- characters in a name. `lead` starts at the last space, and only it is replaced.
function M.complete(lead, line, pos)
  local typed = line:sub(1, pos):match('CarveI%a*!?%s+(.*)$') or lead
  local before = typed:sub(1, #typed - #lead)
  local found = matches(typed)
  local escaped = false
  -- As in M.typed(), an escaped name counts when nothing has it as typed.
  if #found == 0 and typed:find('\\', 1, true) then
    found = matches(unescape(typed))
    escaped = before:find('\\', 1, true) ~= nil
    before = unescape(before)
  end
  return vim.tbl_map(function(path)
    -- Neovim drops a space in front of the argument.
    if before == '' and path:find('^%s') then
      path = './' .. path
    end
    path = path:sub(#before + 1)
    return escaped and path:gsub('\\', '\\\\') or path
  end, found)
end

-- vim.g.carve_command may be a string or a list, e.g. { 'npx', '-y', '@markup-carve/carve' }.
function M.command()
  local cmd = vim.g.carve_command or 'carve'
  if type(cmd) == 'string' then
    return { cmd }
  end
  return vim.deepcopy(cmd)
end

local function run(argv)
  if vim.system then
    local res = vim.system(argv, { text = true }):wait()
    return res.code, res.stdout or '', res.stderr or ''
  end
  local out, err = {}, {}
  local job = vim.fn.jobstart(argv, {
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = function(_, data) out = data end,
    on_stderr = function(_, data) err = data end,
  })
  if job <= 0 then
    return -1, '', 'could not start ' .. argv[1]
  end
  local code = vim.fn.jobwait({ job })[1]
  return code, table.concat(out, '\n'), table.concat(err, '\n')
end

local function fail(msg)
  vim.notify('CarveImport: ' .. msg, vim.log.levels.ERROR)
  return nil, msg
end

-- The buffer that shows `path`, or nil. bufnr() would also take the path as a
-- pattern and return `a.crv.bak` for `a.crv`; bufadd() returns the buffer that
-- bufexists() found. That lookup misses a buffer opened through a file link once
-- the file was replaced on disk, so compare the resolved paths too.
local function buffer_for(path)
  if vim.fn.bufexists(path) == 1 then
    return vim.fn.bufadd(path)
  end
  local real = uv.fs_realpath(path)
  for _, buf in ipairs(real and vim.api.nvim_list_bufs() or {}) do
    local name = vim.api.nvim_buf_get_name(buf)
    if name ~= '' and uv.fs_realpath(name) == real then
      return buf
    end
  end
end

-- Write `data` beside `target`, under a name no other file has.
local function write_temp(target, data)
  local tmp, fd, err, code
  for i = 0, 99 do
    tmp = target .. '.carveimport' .. (i == 0 and '' or i)
    fd, err, code = uv.fs_open(tmp, 'wx', 438) -- 0666, reduced by the umask
    if fd or code ~= 'EEXIST' then
      break
    end
  end
  if not fd then
    return nil, err
  end
  local pos = 0
  while pos < #data do
    local written, write_err = uv.fs_write(fd, data:sub(pos + 1), pos)
    if not written then
      uv.fs_close(fd)
      os.remove(tmp)
      return nil, write_err
    end
    pos = pos + written
  end
  local closed, close_err = uv.fs_close(fd)
  if not closed then
    os.remove(tmp)
    return nil, close_err
  end
  return tmp
end

--- Convert `file` (default: the current buffer's file) and open the result.
--- Returns the target path, or nil and a reason.
---@param file string|nil
---@param opts table|nil { format = string, force = boolean, open = boolean }
function M.import(file, opts)
  opts = opts or {}
  if not file or file == '' then
    file = vim.api.nvim_buf_get_name(0)
  end
  if file == '' then
    return fail('no file given and the buffer has no name')
  end
  file = absolute(file)
  if vim.fn.filereadable(file) ~= 1 then
    return fail('cannot read ' .. file)
  end
  local format = opts.format or M.format_for(file)
  if not format then
    return fail('unknown source format for ' .. file .. ' (known: md, html, djot, bbcode)')
  end
  local target = M.target_for(file)
  if target == file then
    return fail(file .. ' is already a Carve file')
  end
  for _, path in ipairs({ file, target }) do
    local buf = buffer_for(path)
    if buf and vim.bo[buf].modified then
      return fail(path .. ' has unsaved changes; write or discard them first')
    end
  end
  local cmd = M.command()
  if vim.fn.executable(cmd[1]) ~= 1 then
    return fail(cmd[1] .. ' not found on PATH; set g:carve_command')
  end
  if not opts.force and vim.fn.filereadable(target) == 1 then
    if vim.fn.confirm(target .. ' exists. Overwrite?', '&Yes\n&No', 2) ~= 1 then
      return nil, 'canceled'
    end
  end

  vim.list_extend(cmd, { 'import', '--from', format, file })
  local code, stdout, stderr = run(cmd)
  if code ~= 0 then
    local msg = vim.trim(stderr ~= '' and stderr or stdout)
    return fail(string.format('carve import failed (exit %d): %s', code, msg))
  end
  -- carve-js 0.1.7 run through a .bin or global symlink exits 0 without output.
  if not stdout:find('%S') and table.concat(vim.fn.readfile(file), '\n'):find('%S') then
    return fail('carve import printed no output for ' .. vim.fn.fnamemodify(file, ':t')
      .. ' (carve-js 0.1.7 does that when run through a symlink); set g:carve_command')
  end

  -- Write beside the target and rename, so a failed write keeps the old file.
  local tmp, err = write_temp(target, stdout)
  -- vim.fn.rename, unlike os.rename, replaces an existing target on Windows.
  if tmp and vim.fn.rename(tmp, target) ~= 0 then
    os.remove(tmp)
    tmp, err = nil, 'rename failed'
  end
  if not tmp then
    return fail('cannot write ' .. target .. ': ' .. tostring(err))
  end

  if opts.open ~= false then
    local bufnr = buffer_for(target)
    -- A link to a target that did not exist yet is only found now.
    if bufnr and vim.api.nvim_buf_is_loaded(bufnr) and not vim.bo[bufnr].modified then
      vim.api.nvim_buf_call(bufnr, function() vim.cmd('silent! edit!') end)
    end
    local opened, msg = pcall(vim.cmd, 'edit ' .. vim.fn.fnameescape(target))
    if not opened then
      vim.notify('CarveImport: written ' .. target .. ' but not opened: ' .. tostring(msg),
        vim.log.levels.WARN)
    end
  end
  return target
end

return M
