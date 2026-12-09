-- Notes vault helpers: daily and concept notes created from the vault's own
-- templates. The only per-vault input is its path, so the commands and
-- keymaps work from any project, not only when nvim is started in the vault.
local M = {}

local function fill(template_path, subs)
  vim.cmd('0r ' .. vim.fn.fnameescape(template_path))
  for key, val in pairs(subs) do
    vim.cmd(string.format('silent! %%s/{{%s}}/%s/ge', key, val))
  end
  vim.cmd 'normal! G'
end

-- Brings back the agent session named on the cursor line. The daily note's
-- "## Sessions" lines come from the claude-session-log hook and carry the
-- session id as the link target: `[title](claude:<id>)`.
--
-- A session that is still running is only switched to, since resuming it a
-- second time would fork the conversation; a finished one is resumed in a
-- new tab of the current Rex session, from the directory it was started in.
local function resume_session()
  local id = vim.api.nvim_get_current_line():match '%(claude:([%w-]+)%)'
  if not id then return vim.notify('Notes: no agent session on this line', vim.log.levels.WARN) end

  local transcript = vim.fn.glob(vim.fn.expand '~/.claude/projects' .. '/*/' .. id .. '.jsonl', false, true)[1]
  if not transcript then return vim.notify('Notes: the transcript of this session is gone', vim.log.levels.WARN) end

  -- Claude Code only resumes a session from the directory it belongs to.
  local cwd
  for line in io.lines(transcript) do
    cwd = line:match '"cwd":"([^"]+)"'
    if cwd then break end
  end
  if not cwd then return vim.notify('Notes: cannot tell where this session ran', vim.log.levels.WARN) end

  local rex = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. '/rex') or 'rex'
  local command = { 'claude', '--resume', id }
  if not vim.env.REX_SESSION then
    vim.fn.setreg('+', 'cd ' .. vim.fn.shellescape(cwd) .. ' && ' .. table.concat(command, ' '))
    return vim.notify 'Notes: not inside Rex, resume command copied to the clipboard'
  end

  for _, file in ipairs(vim.fn.glob(vim.fn.expand '~/.claude/sessions' .. '/*.json', false, true)) do
    local ok, live = pcall(vim.json.decode, table.concat(vim.fn.readfile(file), '\n'))
    -- Signal 0 only asks whether the process still exists.
    if ok and live.sessionId == id and vim.uv.kill(live.pid, 0) == 0 then
      -- Rex sessions are named after the project directory (see the
      -- sessionizer in rex/init.lua) and keep the agent in the "agent" tab.
      local project = vim.fs.basename(cwd):gsub('[. ]', '_')
      vim.system { rex, 'focus', '-s', project, 'agent' }
      return vim.notify('Notes: session is still running in ' .. project)
    end
  end

  local res = vim
    .system(vim.list_extend({ rex, 'window', 'new', '-s', vim.env.REX_SESSION, 'resumed', '-c', cwd, '--' }, command), { text = true })
    :wait()
  if res.code ~= 0 then vim.notify('Notes: cannot open a Rex tab\n' .. vim.trim(res.stderr or ''), vim.log.levels.ERROR) end
end

function M.setup(opts)
  local vault = vim.fs.normalize(opts.path)
  local group = vim.api.nvim_create_augroup('notes-vault', { clear = true })

  -- Daily file names are `YYYY-MM-DD[-Suffix].md`; the suffix, when present,
  -- becomes the note title instead of the date.
  vim.api.nvim_create_autocmd('BufNewFile', {
    group = group,
    pattern = vault .. '/daily/*.md',
    callback = function()
      local fname = vim.fn.expand '%:t:r'
      local date, suffix = fname:match '^(%d%d%d%d%-%d%d%-%d%d)%-?(.*)$'
      if not date then
        date, suffix = fname, ''
      end
      fill(vault .. '/templates/daily.md', {
        date = date,
        title = suffix ~= '' and suffix or date,
      })
    end,
  })

  vim.api.nvim_create_autocmd('BufNewFile', {
    group = group,
    pattern = vault .. '/concepts/*.md',
    callback = function()
      fill(vault .. '/templates/concept.md', {
        date = os.date '%Y-%m-%d',
        title = (vim.fn.expand('%:t:r'):gsub('-', ' ')),
      })
    end,
  })

  -- Both commands honour modifiers, so `:vert Daily` opens the note in a
  -- vertical split next to the current buffer.
  local function open(path, smods)
    vim.cmd { cmd = smods.vertical and 'split' or 'edit', args = { path }, mods = smods }
  end

  vim.api.nvim_create_user_command('Home', function(o)
    open(vault .. '/home.md', o.smods)
  end, { nargs = '?', desc = 'Open home note' })

  vim.api.nvim_create_user_command('Daily', function(o)
    local name = os.date '%Y-%m-%d'
    -- Catches up on agent sessions whose hook has not fired today, so the
    -- note is complete the moment it is opened.
    vim.system({ vim.fn.expand '~/bin/claude-session-log', '--scan' }):wait(5000)
    if o.args ~= '' then
      name = name .. '-' .. o.args
    end
    open(vault .. '/daily/' .. name .. '.md', o.smods)
  end, { nargs = '?', desc = "Open today's daily note" })

  vim.api.nvim_create_user_command('Concept', function(o)
    open(vault .. '/concepts/' .. o.args:gsub('%s+', '-') .. '.md', o.smods)
  end, { nargs = 1, desc = 'Open a concept note' })
  

  vim.keymap.set('n', '<leader>nh', '<cmd>vertical Home<CR>', { desc = "[N]otes: [H]Home (vsplit)" })
  vim.keymap.set('n', '<leader>nd', '<cmd>vertical Daily<CR>', { desc = "[N]otes: today's [D]aily (vsplit)" })
  -- Enter follows a session link the way it would follow any other link;
  -- everywhere else in the note it keeps its normal meaning.
  vim.api.nvim_create_autocmd({ 'BufRead', 'BufNewFile' }, {
    group = group,
    pattern = vault .. '/*.md',
    callback = function(ev)
      vim.keymap.set('n', '<CR>', function()
        if vim.api.nvim_get_current_line():find('(claude:', 1, true) then
          resume_session()
        else
          vim.api.nvim_feedkeys(vim.keycode '<CR>', 'n', false)
        end
      end, { buffer = ev.buf, desc = 'Notes: open agent session on this line' })
    end,
  })

  vim.keymap.set('n', '<leader>nr', resume_session, { desc = '[N]otes: [R]esume agent session on this line' })
  vim.keymap.set('n', '<leader>nc', ':vertical Concept ', { desc = '[N]otes: [C]oncept (vsplit)' })
end

return M
