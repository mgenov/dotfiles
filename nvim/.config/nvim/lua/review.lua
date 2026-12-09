-- Review comments for code an agent wrote: notes are attached to lines while
-- reading the changes, pile up across files, and are then handed to the agent
-- as one prompt, so nothing has to be copied between the editor and its CLI.
--
-- The agent is the Claude Code session running in a tab of the same Rex
-- session as this nvim. The prompt is pasted into its input box and left
-- unsent, so it can still be extended or reworded there before submitting.
local M = {}

local api = vim.api
local ns = api.nvim_create_namespace 'review-comments'

-- Longer selections are cut in the prompt: the file and line range already
-- identify the code, the excerpt only has to make the reference recognisable.
local max_excerpt = 12

local agent_window = 'agent'

-- { buf, mark, file, first, last, text }; first/last are 1-based, inclusive.
local comments = {}

-- Refreshes a comment's line range from its extmark, which follows edits made
-- since the comment was written. The stored range is kept once the buffer is
-- gone, so the comment can still be sent.
local function locate(c)
  if api.nvim_buf_is_loaded(c.buf) then
    local pos = api.nvim_buf_get_extmark_by_id(c.buf, ns, c.mark, { details = true })
    if pos[1] then
      c.first, c.last = pos[1] + 1, (pos[3] and pos[3].end_row or pos[1]) + 1
    end
  end
  return c
end

local function draw(c)
  c.mark = api.nvim_buf_set_extmark(c.buf, ns, c.first - 1, 0, {
    id = c.mark,
    end_row = c.last - 1,
    sign_text = '┃',
    sign_hl_group = 'DiagnosticInfo',
    virt_lines = { { { '  ┃ ' .. c.text, 'DiagnosticInfo' } } },
  })
end

local function remove(index)
  local c = table.remove(comments, index)
  if api.nvim_buf_is_valid(c.buf) then pcall(api.nvim_buf_del_extmark, c.buf, ns, c.mark) end
end

local function comment_at(buf, line)
  for i, c in ipairs(comments) do
    locate(c)
    if c.buf == buf and c.first <= line and line <= c.last then return i, c end
  end
end

-- Adds a comment on the given lines. Without a range it targets the cursor
-- line, or edits the comment already covering it; an empty answer deletes.
function M.comment(first, last)
  local buf = api.nvim_get_current_buf()
  local file = api.nvim_buf_get_name(buf)
  if file == '' or vim.bo[buf].buftype ~= '' then
    return vim.notify('Review: comments need a file buffer', vim.log.levels.WARN)
  end

  local index, existing
  if not first then
    first = api.nvim_win_get_cursor(0)[1]
    last = first
    index, existing = comment_at(buf, first)
  end

  vim.ui.input({ prompt = 'Review comment: ', default = existing and existing.text or '' }, function(text)
    if not text then return end
    text = vim.trim(text)
    if existing then
      if text == '' then return remove(index) end
      existing.text = text
      return draw(existing)
    end
    if text == '' then return end
    local c = { buf = buf, file = vim.fn.fnamemodify(file, ':.'), first = first, last = last, text = text }
    draw(c)
    table.insert(comments, c)
  end)
end

local function excerpt(c)
  if not api.nvim_buf_is_loaded(c.buf) then return nil end
  local lines = api.nvim_buf_get_lines(c.buf, c.first - 1, math.min(c.last, c.first - 1 + max_excerpt), false)
  if c.last - c.first + 1 > max_excerpt then table.insert(lines, '…') end
  return lines
end

local function prompt()
  local out = { 'Review comments on your changes. Address each of them:', '' }
  for i, c in ipairs(comments) do
    locate(c)
    local range = c.first == c.last and tostring(c.first) or (c.first .. '-' .. c.last)
    table.insert(out, string.format('%d. %s:%s', i, c.file, range))
    local code = excerpt(c)
    if code then
      table.insert(out, '```' .. (api.nvim_buf_is_loaded(c.buf) and vim.bo[c.buf].filetype or ''))
      vim.list_extend(out, code)
      table.insert(out, '```')
    end
    table.insert(out, c.text)
    table.insert(out, '')
  end
  return table.concat(out, '\n')
end

local function rex(args, opts)
  local bin = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. '/rex') or 'rex'
  return vim.system(vim.list_extend({ bin }, args), opts or { text = true }):wait()
end

-- The agent's tab and terminal in this nvim's Rex session, or nil with the
-- reason it cannot be reached.
local function agent()
  local session = vim.env.REX_SESSION
  if not session then return nil, 'nvim is not running inside Rex' end
  local res = rex { 'window', 'list', '-s', session, '--json' }
  local ok, listing = pcall(vim.json.decode, res.stdout or '')
  if res.code ~= 0 or not ok then return nil, 'cannot list Rex tabs' end
  for _, w in ipairs(listing.windows or {}) do
    if w.label == agent_window then return { session = session, window = w.window_id, block = w.focused_block_id } end
  end
  return nil, 'no "' .. agent_window .. '" tab in this Rex session'
end

function M.clear()
  for i = #comments, 1, -1 do
    remove(i)
  end
end

-- Pastes every comment into the agent's input box and switches to its tab.
-- When the agent cannot be reached the prompt goes to the clipboard instead,
-- and the comments are kept either way until the paste has succeeded.
function M.send()
  if #comments == 0 then return vim.notify 'Review: no comments to send' end
  local text = prompt()

  local target, why = agent()
  if not target then
    vim.fn.setreg('+', text)
    return vim.notify('Review: ' .. why .. ', prompt copied to the clipboard', vim.log.levels.WARN)
  end

  -- Bracketed paste keeps the newlines from submitting the prompt line by line.
  local res = rex({ 'send', '-s', target.session, '-b', target.block }, { stdin = '\27[200~' .. text .. '\27[201~', text = true })
  if res.code ~= 0 then
    vim.fn.setreg('+', text)
    return vim.notify('Review: paste failed, prompt copied to the clipboard\n' .. vim.trim(res.stderr or ''), vim.log.levels.ERROR)
  end

  local count = #comments
  M.clear()
  rex { 'focus', '-s', target.session, target.window }
  vim.notify(string.format('Review: %d comment(s) pasted to the agent', count))
end

function M.list()
  if #comments == 0 then return vim.notify 'Review: no comments yet' end
  local items = {}
  for _, c in ipairs(comments) do
    locate(c)
    table.insert(items, { filename = c.file, lnum = c.first, end_lnum = c.last, text = c.text })
  end
  vim.fn.setqflist({}, ' ', { title = 'Review comments', items = items })
  vim.cmd.copen()
end

function M.setup(opts)
  agent_window = opts and opts.window or agent_window

  vim.keymap.set('n', '<leader>rc', function() M.comment() end, { desc = '[R]eview: [C]omment line (edit existing)' })
  vim.keymap.set('x', '<leader>rc', function()
    local a, b = vim.fn.line 'v', vim.fn.line '.'
    api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
    M.comment(math.min(a, b), math.max(a, b))
  end, { desc = '[R]eview: [C]omment selection' })
  vim.keymap.set('n', '<leader>rl', M.list, { desc = '[R]eview: [L]ist comments' })
  vim.keymap.set('n', '<leader>rs', M.send, { desc = '[R]eview: [S]end comments to agent' })
  vim.keymap.set('n', '<leader>rx', M.clear, { desc = '[R]eview: discard all comments' })
end

return M
