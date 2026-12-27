-- Side-by-side review of a whole jj diff, in its own tab of the running nvim.
--
-- `:JJReview [jj diff args]` shows both versions of a file next to each other
-- and lists every changed file in the quickfix window, using the difftool
-- plugin bundled with nvim. `:tabclose` ends the review.
local M = {}

-- The open review: its tabpage and the directory holding both exported sides.
local tab, dir
-- The two diff windows, and for every changed file (by the path shown on the
-- right) its left-hand version and its position in the quickfix list.
local left_win, right_win
local changed = {}

local function close()
  if tab and vim.api.nvim_tabpage_is_valid(tab) and #vim.api.nvim_list_tabpages() > 1 then
    vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
  end
end

-- Runs once the review tab is gone, however it was closed.
local function cleanup()
  if not dir then return end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.startswith(vim.api.nvim_buf_get_name(b), dir .. '/') then pcall(vim.api.nvim_buf_delete, b, { force = true }) end
  end
  vim.fn.delete(dir, 'rf')
  tab, dir = nil, nil
end

-- Keeps the left side in step when the right window moves to another file by
-- other means than the quickfix list, such as go to definition. Diff mode
-- belongs to the window, so unrelated files would otherwise be compared.
local function sync()
  if not tab or vim.api.nvim_get_current_win() ~= right_win or not vim.api.nvim_win_is_valid(left_win) then return end

  local entry = changed[vim.api.nvim_buf_get_name(0)]
  if not entry then
    for _, win in ipairs { left_win, right_win } do
      vim.api.nvim_win_call(win, function() vim.cmd.diffoff() end)
    end
    return
  end

  local left_buf = vim.api.nvim_win_get_buf(left_win)
  if vim.api.nvim_buf_get_name(left_buf) == entry.left and vim.wo[left_win].diff and vim.wo[right_win].diff then return end
  vim.api.nvim_win_call(left_win, function()
    vim.cmd.edit(vim.fn.fnameescape(entry.left))
    vim.cmd.diffthis()
  end)
  vim.cmd.diffthis()
  if vim.fn.getqflist({ title = 0 }).title == 'DiffTool' then vim.fn.setqflist({}, 'a', { idx = entry.idx }) end
end

-- Moves the file list to a column on the left, wide enough for its longest
-- path within reason, and splits the rest evenly between the two versions.
local function place_list()
  local list = vim.fn.getqflist { winid = 0, title = 0 }
  if not tab or vim.api.nvim_get_current_tabpage() ~= tab or list.winid == 0 or list.title ~= 'DiffTool' then return end

  local width = 20
  for _, line in ipairs(vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(list.winid), 0, -1, false)) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  vim.api.nvim_win_set_config(list.winid, { win = -1, split = 'left' })
  vim.wo[list.winid].number = false
  vim.wo[list.winid].relativenumber = false
  vim.wo[list.winid].signcolumn = 'no'
  vim.wo[list.winid].wrap = false
  vim.wo[list.winid].winfixwidth = true
  vim.api.nvim_win_set_width(list.winid, math.min(width + 1, 40))
  vim.cmd.wincmd '='
end

-- Opens the review for the given `jj diff` arguments, replacing an open one.
function M.open(args)
  close()
  cleanup()
  local root = vim.system({ 'jj', 'root' }, { text = true }):wait()
  if root.code ~= 0 then return vim.notify(vim.trim(root.stderr), vim.log.levels.ERROR) end
  root = vim.trim(root.stdout)

  local tmp = vim.fn.tempname()
  vim.fn.mkdir(tmp, 'p')
  tmp = vim.uv.fs_realpath(tmp)
  -- jj deletes its own copies as soon as the tool exits, so keep a copy.
  local cmd = {
    'jj', '--config', 'merge-tools.nvim-export.program="cp"',
    '--config', ('merge-tools.nvim-export.diff-args=["-R", "$left", "$right", "%s"]'):format(tmp),
    'diff', '--tool', 'nvim-export',
  }
  local res = vim.system(vim.list_extend(cmd, args or {}), { text = true }):wait()
  if res.code ~= 0 or vim.fn.isdirectory(tmp .. '/right') == 0 then
    vim.fn.delete(tmp, 'rf')
    return vim.notify(res.code ~= 0 and vim.trim(res.stderr) or 'No changes to review', vim.log.levels.WARN)
  end

  -- Files that match the working copy are linked to it: difftool resolves the
  -- links, so LSP, saving and review comments act on the real file.
  local right = tmp .. '/right'
  for _, f in ipairs(vim.fs.find(function() return true end, { path = right, type = 'file', limit = math.huge })) do
    local real = root .. f:sub(#right + 1)
    if vim.system({ 'cmp', '-s', f, real }):wait().code == 0 then
      vim.uv.fs_unlink(f)
      vim.uv.fs_symlink(real, f)
    end
  end

  dir = tmp
  vim.cmd 'tab split'
  tab = vim.api.nvim_get_current_tabpage()
  vim.cmd.packadd 'nvim.difftool'
  require('difftool').open(tmp .. '/left', right)

  changed = {}
  for i, item in ipairs(vim.fn.getqflist()) do
    changed[item.user_data.right] = { left = item.user_data.left, idx = i }
  end
  right_win = vim.api.nvim_get_current_win()
  left_win = vim.fn.win_getid(vim.fn.winnr 'h')
end

function M.setup()
  local group = vim.api.nvim_create_augroup('jj-review', { clear = true })
  vim.api.nvim_create_autocmd('BufEnter', {
    group = group,
    callback = function()
      if tab then vim.schedule(sync) end
    end,
  })
  -- Deferred, because init.lua sends every quickfix window to the bottom.
  vim.api.nvim_create_autocmd('BufWinEnter', {
    group = group,
    pattern = 'quickfix',
    callback = function()
      if tab then vim.schedule(place_list) end
    end,
  })
  vim.api.nvim_create_autocmd('TabClosed', {
    group = group,
    callback = function()
      vim.schedule(function()
        if tab and not vim.api.nvim_tabpage_is_valid(tab) then cleanup() end
      end)
    end,
  })

  vim.api.nvim_create_user_command('JJReview', function(opts) M.open(opts.fargs) end, { nargs = '*', desc = 'Review a jj diff side by side' })
  vim.keymap.set('n', '<leader>jr', function() M.open() end, { desc = 'jj [r]eview: current change' })
  vim.keymap.set('n', '<leader>jR', function() M.open { '-r', 'trunk()..@' } end, { desc = 'jj [R]eview: stack since trunk' })
end

return M
