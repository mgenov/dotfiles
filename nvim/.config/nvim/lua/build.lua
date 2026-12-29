-- Build, test and run keys that are the same in every project. The tool is
-- picked from the project the current file belongs to, not from its language,
-- so BUILD.bazel, go.mod and the like can be built from as well.
--
--   <leader>bb / bt / br   build, test, run in a split at the bottom
--   <leader>bB / bT        build, test into the quickfix list
--   <leader>bl             repeat the last of these, from any buffer
--   <leader>bg             gazelle (Bazel only)
local M = {}

-- Flags that cut bazel's output down to errors only, so the result fits a
-- small split: no progress, INFO or WARNING lines, and no "Target ... up to
-- date" listing. A clean build prints nothing; buildterm adds the OK line.
local bazel_quiet = '--curses=no --color=yes --noshow_progress --show_result=0 --noannounce_rc'

-- .bazelrc sets --test_output=all for tests; errors-only keeps passing tests
-- silent and shows the log of the failing ones.
local bazel_test = '--test_output=errors --test_summary=terse'

-- Bazel attaches a failing test's log to an `INFO: From Testing //...:`
-- event, so tests can't filter INFO out like builds do — the log would vanish
-- and only the FAIL line would remain. Instead INFO is kept and the plain
-- INFO lines (invocation id, analysis, elapsed time, ...) are dropped here,
-- keeping only the `INFO: From` ones that carry action output. The optional
-- escape sequences match the colour codes that --color=yes wraps the prefix
-- in; anchoring at line start leaves `INFO:` lines inside test logs alone.
local bazel_test_filter = [[--ui_event_filters=-debug,-warning 2>&1 ]]
  .. [[| awk '/^(\033\[[0-9;]*m)*INFO: (\033\[0m)?From / || !/^(\033\[[0-9;]*m)*INFO: /']]

-- minimal error style leaves out the command lines, and --summary none drops
-- the "Build Summary" step tree. What is left is the compiler error itself.
local zig_quiet = ' --error-style minimal --summary none'

-- Every tool maps an action to a command to run from the project root. `rel`
-- is the current file's directory relative to that root, '' for the root.
--   label  what to show and what one would type by hand
--   cmd    the same with output-reducing flags, for the split
--   list   the form whose plain output is parsed for the quickfix list
local tools = {
  bazel = function(action, rel)
    if action == 'run' then return nil, 'Bazel runs a single target, not a package' end
    local package = '//' .. (rel == '' and '' or rel .. '/') .. '...'
    local target = vim.fn.shellescape(package)
    local test = action == 'test'
    return {
      label = ('bazel %s %s%s'):format(action, test and bazel_test .. ' ' or '', package),
      -- pipefail makes a filtered command report bazel's exit status, not awk's.
      cmd = test and ('set -o pipefail; bazel test %s %s %s %s'):format(bazel_quiet, bazel_test, target, bazel_test_filter)
        or ('bazel build %s %s --ui_event_filters=-info,-debug,-warning'):format(bazel_quiet, target),
      list = ('bazel %s --color=no --curses=no %s%s'):format(action, test and bazel_test .. ' ' or '', target),
    }
  end,

  go = function(action, rel)
    local dir = './' .. rel
    if action == 'run' then
      return { label = 'go run ' .. dir, cmd = 'go run ' .. vim.fn.shellescape(dir) }
    end
    local package = (rel == '' and './' or dir .. '/') .. '...'
    -- Without -o, building a lone main package leaves its binary in the root.
    local cmd = action == 'build' and 'go build -o /dev/null ' or 'go test '
    return { label = ('go %s %s'):format(action, package), cmd = cmd .. vim.fn.shellescape(package) }
  end,

  zig = function(action)
    local label = action == 'build' and 'zig build' or 'zig build ' .. action
    return { label = label, cmd = label .. zig_quiet }
  end,
}

-- The nearest marker wins, so a Zig project nested in a Go repository is built
-- with Zig. In the same directory Bazel comes first: its workspaces also carry
-- a go.mod, for the editor and `go get`.
local markers = {
  { 'MODULE.bazel', 'bazel' },
  { 'WORKSPACE', 'bazel' },
  { 'WORKSPACE.bazel', 'bazel' },
  { 'go.mod', 'go' },
  { 'build.zig', 'zig' },
}

local function warn(text) vim.notify(text, vim.log.levels.WARN) end

-- Returns the tool's name, the project root and the file's directory.
local function project()
  local file = vim.api.nvim_buf_get_name(0)
  -- Falling back to nvim's cwd here could start a build of a whole monorepo.
  if vim.bo.buftype ~= '' or file == '' then return warn 'Build: not in a file' end
  local dir = vim.fs.dirname(vim.fs.abspath(file))
  local root = vim.fs.root(dir, { vim.tbl_map(function(m) return m[1] end, markers) })
  if not root then return warn('Build: no Bazel, Go or Zig project above ' .. dir) end
  for _, m in ipairs(markers) do
    if vim.uv.fs_stat(vim.fs.joinpath(root, m[1])) then return m[2], root, dir end
  end
end

-- Compilers print paths relative to the root, but `go test` prints the bare
-- file name, which may be in any package below the one being tested.
local function locate(name, job)
  if vim.startswith(name, '/') then return name end
  if not name:find '/' then
    local found = vim.fs.find(name, { path = job.dir, type = 'file', limit = 2 })
    return #found == 1 and found[1] or nil
  end
  local path = vim.fs.normalize(vim.fs.joinpath(job.root, name))
  return vim.uv.fs_stat(path) and path or nil
end

local function parse(output, job)
  local items = {}
  for line in vim.gsplit(output, '\n') do
    -- `path:line: text` or `path:line:col: text`. Bazel's own `ERROR: /path`
    -- lines do not match; they only wrap the compiler error that follows.
    local name, lnum, rest = line:match '^%s*([^%s:]+):(%d+):(.*)$'
    if name then
      local col, text = rest:match '^(%d+):(.*)$'
      local path = locate(name, job)
      table.insert(items, {
        filename = path,
        lnum = path and tonumber(lnum) or nil,
        col = path and tonumber(col) or nil,
        text = path and vim.trim(text or rest) or vim.trim(line),
      })
    end
  end
  return items
end

local title = 'Build: '
local latest = 0

local function to_quickfix(job)
  latest = latest + 1
  local id = latest
  vim.notify('Running ' .. job.label .. '…')
  local cmd = { vim.o.shell, vim.o.shellcmdflag, (job.list or job.cmd) .. ' 2>&1' }
  vim.system(cmd, { cwd = job.root, text = true }, vim.schedule_wrap(function(out)
    if id ~= latest then return end -- a newer run has replaced this one
    local items = out.code ~= 0 and parse(out.stdout, job) or {}
    if #items > 0 then
      vim.fn.setqflist({}, ' ', { title = title .. job.label, items = items })
      -- The command ran in the background, so leave the cursor where it is.
      local win = vim.api.nvim_get_current_win()
      vim.cmd 'botright copen'
      vim.api.nvim_set_current_win(win)
      return vim.notify('✗ ' .. job.label, vim.log.levels.ERROR)
    end
    -- Errors of an earlier build are stale now; any other list is left alone.
    if vim.startswith(vim.fn.getqflist({ title = 0 }).title, title) then
      vim.fn.setqflist({}, 'r', { title = title .. job.label, items = {} })
      vim.cmd 'cclose'
    end
    if out.code == 0 then return vim.notify('✓ ' .. job.label) end
    vim.notify(('✗ %s, with no file to jump to:\n%s'):format(job.label, vim.trim(out.stdout)), vim.log.levels.ERROR)
  end))
end

local last

local function start(job)
  last = job
  if job.quickfix then return to_quickfix(job) end
  -- A program's own output is the result, so only builds and tests get the
  -- OK/FAILED line.
  require('buildterm').run(job.cmd, { label = job.label, cwd = job.root, status = job.action ~= 'run' })
end

local function run(action, quickfix)
  local tool, root, dir = project()
  if not tool then return end
  local rel = vim.fs.relpath(root, dir)
  local job, reason = tools[tool](action, rel == '.' and '' or rel)
  if not job then return warn('Build: ' .. reason) end
  start(vim.tbl_extend('error', job, { action = action, quickfix = quickfix, root = root, dir = dir }))
end

-- Refreshes gopls afterwards, so that it sees the new BUILD targets.
local function gazelle(restart_gopls)
  local tool, root = project()
  if not tool then return end
  if tool ~= 'bazel' then return warn 'Build: gazelle needs a Bazel project' end
  vim.notify 'Running gazelle…'
  vim.system({ 'bazel', 'run', '//:gazelle' }, { cwd = root, text = true }, vim.schedule_wrap(function(out)
    if out.code ~= 0 then return vim.notify('gazelle failed:\n' .. out.stderr, vim.log.levels.ERROR) end
    restart_gopls()
    vim.notify 'gazelle done, gopls restarted'
  end))
end

function M.setup(opts)
  local function map(key, fn, desc) vim.keymap.set('n', '<leader>b' .. key, fn, { desc = desc }) end
  map('b', function() run 'build' end, 'Build')
  map('t', function() run 'test' end, 'Test')
  map('r', function() run 'run' end, 'Run')
  map('B', function() run('build', true) end, 'Build into quickfix')
  map('T', function() run('test', true) end, 'Test into quickfix')
  map('g', function() gazelle(opts.restart_gopls) end, 'Gazelle')
  map('l', function()
    if not last then return warn 'Build: nothing to repeat yet' end
    start(last)
  end, 'Repeat the last build command')
end

return M
