-- Set <space> as the leader key
-- See `:help mapleader`
--  NOTE: Must happen before plugins are loaded (otherwise wrong leader will be used)
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Set to true if you have a Nerd Font installed and selected in the terminal
vim.g.have_nerd_font = false

-- Disable the python3 provider. No plugins here use pynvim, and probing for the
-- provider host costs ~1s the first time it's triggered in a session. Opening a
-- Bazel file hits it: Neovim's built-in bzl ftplugin/indent source the Python
-- ones (Starlark is Python-flavored), which probe the provider — making the first
-- BUILD/.bzl open sluggish. Disabling it keeps the vimscript indent/comment logic.
vim.g.loaded_python3_provider = 0

-- [[ Setting options ]]
-- See `:help vim.o`
-- NOTE: You can change these options as you wish!
--  For more options, you can see `:help option-list`

-- Make line numbers default
vim.o.number = true
-- You can also add relative line numbers, to help with jumping.
--  Experiment for yourself to see if you like it!
vim.o.relativenumber = true

-- Enable mouse mode, can be useful for resizing splits for example!
vim.o.mouse = 'a'

-- Don't show the mode, since it's already in the status line
vim.o.showmode = false

-- Sync clipboard between OS and Neovim.
--  Schedule the setting after `UiEnter` because it can increase startup-time.
--  Remove this option if you want your OS clipboard to remain independent.
--  See `:help 'clipboard'`
vim.schedule(function() vim.o.clipboard = 'unnamedplus' end)

-- Enable break indent
vim.o.breakindent = true

-- Enable undo/redo changes even after closing and reopening a file
vim.o.undofile = true

-- Case-insensitive searching UNLESS \C or one or more capital letters in the search term
vim.o.ignorecase = true
vim.o.smartcase = true

-- Keep signcolumn on by default
vim.o.signcolumn = 'yes'

-- Decrease update time
vim.o.updatetime = 250

-- Decrease mapped sequence wait time
vim.o.timeoutlen = 300

-- Configure how new splits should be opened
vim.o.splitright = true
vim.o.splitbelow = true


vim.o.exrc = true

require('notes').setup { path = '~/work/notes' }
require('proofread').setup()
require('review').setup()
require('jjreview').setup()

-- Sets how neovim will display certain whitespace characters in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
--
--  Notice listchars is set using `vim.opt` instead of `vim.o`.
--  It is very similar to `vim.o` but offers an interface for conveniently interacting with tables.
--   See `:help lua-options`
--   and `:help lua-guide-options`
vim.o.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

-- Preview substitutions live, as you type!
vim.o.inccommand = 'split'

-- Show which line your cursor is on
vim.o.cursorline = true

-- Minimal number of screen lines to keep above and below the cursor.
vim.o.scrolloff = 10

-- if performing an operation that would fail due to unsaved changes in the buffer (like `:q`),
-- instead raise a dialog asking if you wish to save the current file(s)
-- See `:help 'confirm'`
vim.o.confirm = true

-- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`

-- Clear highlights on search when pressing <Esc> in normal mode
--  See `:help hlsearch`
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- Diagnostic Config & Keymaps
-- See :help vim.diagnostic.Opts
vim.diagnostic.config {
  update_in_insert = false,
  severity_sort = true,
  float = { border = 'rounded', source = 'if_many' },
  underline = { severity = { min = vim.diagnostic.severity.WARN } },

  -- Can switch between these as you prefer
  virtual_text = true, -- Text shows up at the end of the line
  virtual_lines = false, -- Text shows up underneath the line, with virtual lines

  -- Auto open the float, so you can easily read the errors when jumping with `[d` and `]d`
  jump = {
    on_jump = function(diagnostic, bufnr)
      if diagnostic then vim.diagnostic.open_float { bufnr = bufnr, scope = 'cursor', focus = false } end
    end,
  },
}

vim.keymap.set('n', '<leader>q', vim.diagnostic.setqflist, { desc = 'Open diagnostic [Q]uickfix list' })

-- Step through the quickfix list (grep hits, references, diagnostics) with
-- base-layer keys; the built-in ]q / [q need the Corne's symbol layer. In
-- normal mode <C-n>/<C-p> only duplicate j/k, so nothing useful is lost.
-- At either end the list wraps around instead of stopping with E553.
local function qf_step(step_cmd, wrap_cmd)
  return function()
    local ok, err = pcall(vim.cmd, step_cmd)
    if ok then return end
    if err:match 'E553' then
      vim.cmd(wrap_cmd)
    else
      vim.notify((err:gsub('^.-E%d+: ', '')), vim.log.levels.WARN)
    end
  end
end
vim.keymap.set('n', '<C-n>', qf_step('cnext', 'cfirst'), { desc = 'Next quickfix item' })
vim.keymap.set('n', '<C-p>', qf_step('cprev', 'clast'), { desc = 'Previous quickfix item' })
vim.keymap.set('n', '<leader>Q', function()
  if vim.fn.getqflist({ winid = 0 }).winid ~= 0 then
    vim.cmd.cclose()
  else
    vim.cmd.copen()
  end
end, { desc = 'Toggle [Q]uickfix window' })
vim.keymap.set('n', '<leader>w', '<cmd>write<CR>', { desc = '[W]rite buffer' })
vim.keymap.set({ 'n', 'i', 'x' }, '<C-s>', '<cmd>write<CR>', { desc = 'Save buffer' })
vim.keymap.set("x", "<leader>p", [["_dP]])

-- Copy the current file's path to the system clipboard for pasting into other
-- apps (chat, terminal, agents). The `path:line` forms match what compilers
-- and most tools accept as a location.
local function copy_path(text)
  vim.fn.setreg('+', text)
  vim.notify('Copied ' .. text)
end
vim.keymap.set('n', '<leader>yp', function() copy_path(vim.fn.expand '%:.') end, { desc = '[Y]ank relative [p]ath' })
vim.keymap.set('n', '<leader>yP', function() copy_path(vim.fn.expand '%:p') end, { desc = '[Y]ank absolute [P]ath' })
vim.keymap.set('n', '<leader>yf', function() copy_path(vim.fn.expand '%:t') end, { desc = '[Y]ank [f]ile name' })
vim.keymap.set('n', '<leader>yl', function()
  copy_path(('%s:%d'):format(vim.fn.expand '%:.', vim.fn.line '.'))
end, { desc = '[Y]ank path:[l]ine' })
vim.keymap.set('x', '<leader>yl', function()
  local first, last = vim.fn.line 'v', vim.fn.line '.'
  if first > last then
    first, last = last, first
  end
  copy_path(('%s:%d-%d'):format(vim.fn.expand '%:.', first, last))
end, { desc = '[Y]ank path:[l]ine range' })

-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.
--
-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- TIP: Disable arrow keys in normal mode
-- vim.keymap.set('n', '<left>', '<cmd>echo "Use h to move!!"<CR>')
-- vim.keymap.set('n', '<right>', '<cmd>echo "Use l to move!!"<CR>')
-- vim.keymap.set('n', '<up>', '<cmd>echo "Use k to move!!"<CR>')
-- vim.keymap.set('n', '<down>', '<cmd>echo "Use j to move!!"<CR>')

-- Keybinds to make split navigation easier.
--  Use CTRL+<hjkl> to switch between windows
--
--  See `:help wincmd` for a list of all window commands
local mcursor_ns = vim.api.nvim_create_namespace 'nvim.multicursor'

-- Returns true when there were multicursors to clear in the current buffer.
local function clear_multicursors()
  if #vim.api.nvim_buf_get_extmarks(0, mcursor_ns, 0, -1, { limit = 1 }) == 0 then return false end
  vim.api.nvim_buf_clear_namespace(0, mcursor_ns, 0, -1)
  return true
end

-- Moves between nvim splits; at the outermost split the move continues into
-- the neighbouring Rex pane. Rex hands ctrl+h/j/k/l to nvim while it runs in
-- the pane, so nvim has to pass the move back.
for key, dir in pairs { h = 'left', j = 'down', k = 'up', l = 'right' } do
  vim.keymap.set('n', '<C-' .. key .. '>', function()
    -- <C-l> is also nvim's own key for clearing multicursors, so that comes
    -- first while there are any.
    if key == 'l' and clear_multicursors() then return end
    local win = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(key)
    if win == vim.api.nvim_get_current_win() and vim.env.REX_SESSION then
      vim.system { 'rex', 'focus', dir }
    end
  end, { desc = 'Focus ' .. dir .. ' (split or Rex pane)' })
end
vim.keymap.set('i', 'jk', '<Esc>')
vim.keymap.set('i', '<C-c>', '<Esc>')
vim.keymap.set("n", "<leader>ee", "oif err != nil {<CR>return err<CR>}<Esc>ki", { desc = "Go: Insert error check" })

-- NOTE: Some terminals have colliding keymaps or are not able to send distinct keycodes
-- vim.keymap.set("n", "<C-S-h>", "<C-w>H", { desc = "Move window to the left" })
-- vim.keymap.set("n", "<C-S-l>", "<C-w>L", { desc = "Move window to the right" })
-- vim.keymap.set("n", "<C-S-j>", "<C-w>J", { desc = "Move window to the lower" })
-- vim.keymap.set("n", "<C-S-k>", "<C-w>K", { desc = "Move window to the upper" })

-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.hl.hl_op()`
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
  callback = function() vim.hl.hl_op() end,
})

-- Quickfix always spans the full width at the bottom, even with vertical
-- splits open (without this it opens inside the current split's column).
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('quickfix-bottom', { clear = true }),
  pattern = 'qf',
  callback = function()
    vim.cmd.wincmd 'J'
  end,
})

-- Run gopls source.organizeImports on Go save (replaces the slow goimports CLI; uses
-- gopls's bazel-aware index and honors `formatting.local`).
vim.api.nvim_create_autocmd('BufWritePre', {
  group = vim.api.nvim_create_augroup('go-organize-imports', { clear = true }),
  pattern = '*.go',
  callback = function()
    local params = vim.lsp.util.make_range_params(0, 'utf-8')
    params.context = { only = { 'source.organizeImports' }, diagnostics = {} }
    local results = vim.lsp.buf_request_sync(0, 'textDocument/codeAction', params, 2000)
    for _, res in pairs(results or {}) do
      for _, action in ipairs(res.result or {}) do
        if action.edit then vim.lsp.util.apply_workspace_edit(action.edit, 'utf-8') end
      end
    end
  end,
})

-- Go: continue the `//` comment leader when pressing <Enter> in insert mode
-- (formatoptions `r`; Neovim's default omits it, so Go otherwise doesn't).
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('go-comment-continue', { clear = true }),
  pattern = 'go',
  callback = function()
    vim.opt_local.formatoptions:append 'r'
  end,
})

-- Treat Bazel BUILD/WORKSPACE/.bzl files as starlark (filetype `bzl`)
vim.filetype.add {
  extension = {
    bzl = 'bzl',
    bazel = 'bzl',
  },
  filename = {
    BUILD = 'bzl',
    ['BUILD.bazel'] = 'bzl',
    WORKSPACE = 'bzl',
    ['WORKSPACE.bazel'] = 'bzl',
    ['MODULE.bazel'] = 'bzl',
  },
}

-- Stop all gopls clients and re-fire FileType on every loaded Go buffer so a fresh client attaches.
-- Avoids depending on `:LspRestart` which is provided by nvim-lspconfig and may not be loaded.
local function restart_gopls()
  for _, c in ipairs(vim.lsp.get_clients { name = 'gopls' }) do
    c:stop(true)
  end
  vim.defer_fn(function()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == 'go' then
        vim.api.nvim_exec_autocmds('FileType', { buffer = buf, modeline = false })
      end
    end
  end, 200)
end

vim.api.nvim_create_user_command('LspRestart', restart_gopls, { desc = 'Restart gopls and re-attach Go buffers' })

-- Open the LSP log file. If it doesn't exist yet (no LSP events logged at the current
-- log level), nvim opens an empty buffer at the canonical path so it's visible where
-- logs will land — bump verbosity with `:lua vim.lsp.set_log_level('debug')` to populate.
vim.api.nvim_create_user_command('LspLog', function()
  local path = vim.lsp.log.get_filename()
  if vim.uv.fs_stat(path) then
    vim.cmd('edit ' .. vim.fn.fnameescape(path))
  else
    vim.notify('LSP log not created yet at ' .. path .. '\nRun :lua vim.lsp.set_log_level("debug") to populate.', vim.log.levels.WARN)
  end
end, { desc = 'Open the LSP log file' })

-- Run gazelle and refresh gopls so new BUILD targets are picked up immediately
vim.keymap.set('n', '<leader>bg', function()
  vim.notify('Running gazelle…', vim.log.levels.INFO)
  vim.system({ 'bazel', 'run', '//:gazelle' }, { text = true }, function(out)
    vim.schedule(function()
      if out.code == 0 then
        restart_gopls()
        vim.notify('gazelle done; gopls restarted', vim.log.levels.INFO)
      else
        vim.notify('gazelle failed:\n' .. (out.stderr or ''), vim.log.levels.ERROR)
      end
    end)
  end)
end, { desc = '[B]azel: run [G]azelle + restart gopls' })

-- [[ Install `lazy.nvim` plugin manager ]]
--    See `:help lazy.nvim.txt` or https://github.com/folke/lazy.nvim for more info
local lazypath = vim.fn.stdpath 'data' .. '/lazy/lazy.nvim'
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = 'https://github.com/folke/lazy.nvim.git'
  local out = vim.fn.system { 'git', 'clone', '--filter=blob:none', '--branch=stable', lazyrepo, lazypath }
  if vim.v.shell_error ~= 0 then error('Error cloning lazy.nvim:\n' .. out) end
end

---@type vim.Option
local rtp = vim.opt.rtp
rtp:prepend(lazypath)

-- [[ Configure and install plugins ]]
--
--  To check the current status of your plugins, run
--    :Lazy
--
--  You can press `?` in this menu for help. Use `:q` to close the window
--
--  To update plugins you can run
--    :Lazy update
--
-- NOTE: Here is where you install your plugins.
require('lazy').setup({
  -- NOTE: Plugins can be added via a link or github org/name. To run setup automatically, use `opts = {}`
  { 'NMAC427/guess-indent.nvim', opts = {} },
    -- Alternatively, use `config = function() ... end` for full control over the configuration.
  -- If you prefer to call `setup` explicitly, use:
  --    {
  --        'algmyr/vcsigns.nvim',
  --        config = function()
  --            require('vcsigns').setup({
  --                -- Your vcsigns configuration here
  --            })
  --        end,
  --    }
  --
  -- Here is a more advanced example where we pass configuration
  -- options to `vcsigns.nvim`.
  --
  -- See `:help vcsigns` to understand what the configuration keys do
  { -- VCS-agnostic gutter signs and hunk operations (Git, jj, Mercurial)
    'algmyr/vcsigns.nvim',
    dependencies = {
      'algmyr/vclib.nvim',
      'lewis6991/async.nvim',
    },
    config = function()
      require('vcsigns').setup {
        -- Compare the working copy with its parent, the usual jj workflow.
        target_commit = 1,
      }

      local actions = require('vcsigns.actions')
      vim.keymap.set('n', ']c', function() actions.hunk_next { count = vim.v.count1 } end, { desc = 'Next VCS hunk' })
      vim.keymap.set('n', '[c', function() actions.hunk_prev { count = vim.v.count1 } end, { desc = 'Previous VCS hunk' })
      vim.keymap.set('n', '<leader>hp', function() actions.toggle_hunk_diff() end, { desc = 'Preview VCS hunk' })
      vim.keymap.set('n', '<leader>hu', function() actions.hunk_undo() end, { desc = 'Undo VCS hunk' })
      vim.keymap.set('v', '<leader>hu', function() actions.hunk_undo() end, { desc = 'Undo VCS hunks' })
      vim.keymap.set('n', '<leader>hv', function() actions.diffview() end, { desc = 'View VCS diff' })
    end,
  },

  -- NOTE: Plugins can also be configured to run Lua code when they are loaded.
  --
  -- This is often very useful to both group configuration, as well as handle
  -- lazy loading plugins that don't need to be loaded immediately at startup.
  --
  -- For example, in the following configuration, we use:
  --  event = 'VimEnter'
  --
  -- which loads which-key before all the UI elements are loaded. Events can be
  -- normal autocommands events (`:help autocmd-events`).
  --
  -- Then, because we use the `opts` key (recommended), the configuration runs
  -- after the plugin has been loaded as `require(MODULE).setup(opts)`.

  { -- Useful plugin to show you pending keybinds.
    'folke/which-key.nvim',
    event = 'VimEnter',
    ---@module 'which-key'
    ---@type wk.Opts
    ---@diagnostic disable-next-line: missing-fields
    opts = {
      preset = "modern",
      -- delay between pressing a key and opening which-key (milliseconds)
      delay = 0,
      icons = { mappings = vim.g.have_nerd_font },

      -- Document existing key chains
      spec = {
        { '<leader>s', group = '[S]earch', mode = { 'n', 'v' } },
        { '<leader>r', group = '[R]eview', mode = { 'n', 'v' } },
        { '<leader>t', group = '[T]oggle' },
        { '<leader>h', group = 'VCS [H]unk', mode = { 'n', 'v' } }, -- Enable vcsigns mappings first
        { '<leader>j', group = '[J]ujutsu' },
        { 'gr', group = 'LSP Actions', mode = { 'n' } },
      },
    },
    keys = {
    {
      "<leader>?",
      function()
        require("which-key").show({ global = false })
      end,
      desc = "Buffer Local Keymaps (which-key)",
    },
  },
  },

  -- NOTE: Plugins can specify dependencies.
  --
  -- The dependencies are proper plugin specifications as well - anything
  -- you do for a plugin at the top level, you can do for a dependency.
  --
  -- Use the `dependencies` key to specify the dependencies of a particular plugin

  { -- Fuzzy Finder (files, lsp, etc)
    'nvim-telescope/telescope.nvim',
    -- By default, Telescope is included and acts as your picker for everything.

    -- If you would like to switch to a different picker (like snacks, or fzf-lua)
    -- you can disable the Telescope plugin by setting enabled to false and enable
    -- your replacement picker by requiring it explicitly (e.g. 'custom.plugins.snacks')

    -- Note: If you customize your config for yourself,
    -- it’s best to remove the Telescope plugin config entirely
    -- instead of just disabling it here, to keep your config clean.
    enabled = true,
    event = 'VimEnter',
    dependencies = {
      'nvim-lua/plenary.nvim',
      'zschreur/telescope-jj.nvim',
      { -- If encountering errors, see telescope-fzf-native README for installation instructions
        'nvim-telescope/telescope-fzf-native.nvim',

        -- `build` is used to run some command when the plugin is installed/updated.
        -- This is only run then, not every time Neovim starts up.
        build = 'make',

        -- `cond` is a condition used to determine whether this plugin should be
        -- installed and loaded.
        cond = function() return vim.fn.executable 'make' == 1 end,
      },
      { 'nvim-telescope/telescope-ui-select.nvim' },

      -- Useful for getting pretty icons, but requires a Nerd Font.
      { 'nvim-tree/nvim-web-devicons', enabled = vim.g.have_nerd_font },
    },
    config = function()
      -- Telescope is a fuzzy finder that comes with a lot of different things that
      -- it can fuzzy find! It's more than just a "file finder", it can search
      -- many different aspects of Neovim, your workspace, LSP, and more!
      --
      -- The easiest way to use Telescope, is to start by doing something like:
      --  :Telescope help_tags
      --
      -- After running this command, a window will open up and you're able to
      -- type in the prompt window. You'll see a list of `help_tags` options and
      -- a corresponding preview of the help.
      --
      -- Two important keymaps to use while in Telescope are:
      --  - Insert mode: <c-/>
      --  - Normal mode: ?
      --
      -- This opens a window that shows you all of the keymaps for the current
      -- Telescope picker. This is really useful to discover what Telescope can
      -- do as well as how to actually do it!

      -- [[ Configure Telescope ]]
      -- See `:help telescope` and `:help telescope.setup()`
      require('telescope').setup {
        -- You can put your default mappings / updates / etc. in here
        --  All the info you're looking for is in `:help telescope.setup()`
        --
        defaults = { path_display = { "truncate" } },
        -- defaults = {
        --   mappings = {
        --     i = { ['<c-enter>'] = 'to_fuzzy_refine' },
        --   },
        -- },
        -- pickers = {}
        extensions = {
          ['ui-select'] = { require('telescope.themes').get_dropdown() },
        },
      }

      -- Enable Telescope extensions if they are installed
      pcall(require('telescope').load_extension, 'fzf')
      pcall(require('telescope').load_extension, 'ui-select')
      pcall(require('telescope').load_extension, 'jj')

      -- See `:help telescope.builtin`
      local builtin = require 'telescope.builtin'
      vim.keymap.set('n', '<leader>sh', builtin.help_tags, { desc = '[S]earch [H]elp' })
      -- Moving through the list applies each scheme live; <Esc> restores the
      -- original, <CR> keeps the highlighted one for this session only.
      vim.keymap.set('n', '<leader>tc', function()
        builtin.colorscheme { enable_preview = true, ignore_builtins = true }
      end, { desc = '[T]ry [C]olorscheme' })
      vim.keymap.set('n', '<leader>sk', builtin.keymaps, { desc = '[S]earch [K]eymaps' })
      vim.keymap.set('n', '<leader>sf', builtin.find_files, { desc = '[S]earch [F]iles' })
      vim.keymap.set('n', '<leader>ss', builtin.builtin, { desc = '[S]earch [S]elect Telescope' })
      vim.keymap.set({ 'n', 'v' }, '<leader>sw', builtin.grep_string, { desc = '[S]earch current [W]ord' })
      vim.keymap.set('n', '<leader>sg', builtin.live_grep, { desc = '[S]earch by [G]rep' })
      vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' })
      vim.keymap.set('n', '<leader>sr', builtin.resume, { desc = '[S]earch [R]esume' })
      vim.keymap.set('n', '<leader>s.', builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
      vim.keymap.set('n', '<leader>sc', builtin.commands, { desc = '[S]earch [C]ommands' })
      vim.keymap.set('n', '<leader><leader>', builtin.buffers, { desc = '[ ] Find existing buffers' })
      vim.keymap.set('n', '<leader>gs', function()
        local jj_root = vim.system({ 'jj', 'root' }, { text = true }):wait()
        if jj_root.code == 0 then
          require('telescope').extensions.jj.diff()
        else
          builtin.git_status()
        end
      end, { desc = 'VCS [S]tatus' })
      vim.keymap.set('n', '<C-d>', '<C-d>zz')
      vim.keymap.set('n', '<C-u>', '<C-u>zz')
      vim.keymap.set('n', '<C-f>', '<C-f>zz')
      vim.keymap.set('n', '<C-b>', '<C-b>zz')


      -- This runs on LSP attach per buffer (see main LSP attach function in 'neovim/nvim-lspconfig' config for more info,
      -- it is better explained there). This allows easily switching between pickers if you prefer using something else!
      vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('telescope-lsp-attach', { clear = true }),
        callback = function(event)
          local buf = event.buf

          -- Find references for the word under your cursor.
          vim.keymap.set('n', 'grr', builtin.lsp_references, { buffer = buf, desc = '[G]oto [R]eferences' })

          -- Jump to the implementation of the word under your cursor.
          -- Useful when your language has ways of declaring types without an actual implementation.
          vim.keymap.set('n', 'gri', builtin.lsp_implementations, { buffer = buf, desc = '[G]oto [I]mplementation' })

          -- Jump to the definition of the word under your cursor.
          -- This is where a variable was first declared, or where a function is defined, etc.
          -- To jump back, press <C-t>.
          vim.keymap.set('n', 'grd', builtin.lsp_definitions, { buffer = buf, desc = '[G]oto [D]efinition' })

          -- Fuzzy find all the symbols in your current document.
          -- Symbols are things like variables, functions, types, etc.
          vim.keymap.set('n', 'gO', builtin.lsp_document_symbols, { buffer = buf, desc = 'Open Document Symbols' })

          -- Fuzzy find all the symbols in your current workspace.
          -- Similar to document symbols, except searches over your entire project.
          vim.keymap.set('n', 'gW', builtin.lsp_dynamic_workspace_symbols, { buffer = buf, desc = 'Open Workspace Symbols' })

          -- Jump to the type of the word under your cursor.
          -- Useful when you're not sure what type a variable is and you want to see
          -- the definition of its *type*, not where it was *defined*.
          vim.keymap.set('n', 'grt', builtin.lsp_type_definitions, { buffer = buf, desc = '[G]oto [T]ype Definition' })
        end,
      })

      -- Override default behavior and theme when searching
      vim.keymap.set('n', '<leader>/', function()
        -- You can pass additional configuration to Telescope to change the theme, layout, etc.
        builtin.current_buffer_fuzzy_find(require('telescope.themes').get_dropdown {
          winblend = 10,
          previewer = false,
        })
      end, { desc = '[/] Fuzzily search in current buffer' })

      -- It's also possible to pass additional configuration options.
      --  See `:help telescope.builtin.live_grep()` for information about particular keys
      vim.keymap.set(
        'n',
        '<leader>s/',
        function()
          builtin.live_grep {
            grep_open_files = true,
            prompt_title = 'Live Grep in Open Files',
          }
        end,
        { desc = '[S]earch [/] in Open Files' }
      )

      -- Shortcut for searching your Neovim configuration files
      vim.keymap.set('n', '<leader>sn', function() builtin.find_files { cwd = vim.fn.stdpath 'config' } end, { desc = '[S]earch [N]eovim files' })
    end,

      -- Search in a specific directory
    vim.keymap.set('n', '<leader>sp', function()
        local path = vim.fn.input("Search in path: ", "", "dir")
        require('telescope.builtin').live_grep({
            search_dirs = {path}
        })
    end, { desc = "[S]earch in [P]ath" })
  },

  -- LSP Plugins
  {
    -- Main LSP Configuration
    'neovim/nvim-lspconfig',
    dependencies = {
      -- Automatically install LSPs and related tools to stdpath for Neovim
      -- Mason must be loaded before its dependents so we need to set it up here.
      -- NOTE: `opts = {}` is the same as calling `require('mason').setup({})`
      {
        'mason-org/mason.nvim',
        ---@module 'mason.settings'
        ---@type MasonSettings
        ---@diagnostic disable-next-line: missing-fields
        opts = {},
      },
      -- Maps LSP server names between nvim-lspconfig and Mason package names.
      'mason-org/mason-lspconfig.nvim',
      'WhoIsSethDaniel/mason-tool-installer.nvim',

      -- Useful status updates for LSP.
      { 'j-hui/fidget.nvim', opts = {} },
    },
    config = function()
      -- Brief aside: **What is LSP?**
      --
      -- LSP is an initialism you've probably heard, but might not understand what it is.
      --
      -- LSP stands for Language Server Protocol. It's a protocol that helps editors
      -- and language tooling communicate in a standardized fashion.
      --
      -- In general, you have a "server" which is some tool built to understand a particular
      -- language (such as `gopls`, `lua_ls`, `rust_analyzer`, etc.). These Language Servers
      -- (sometimes called LSP servers, but that's kind of like ATM Machine) are standalone
      -- processes that communicate with some "client" - in this case, Neovim!
      --
      -- LSP provides Neovim with features like:
      --  - Go to definition
      --  - Find references
      --  - Autocompletion
      --  - Symbol Search
      --  - and more!
      --
      -- Thus, Language Servers are external tools that must be installed separately from
      -- Neovim. This is where `mason` and related plugins come into play.
      --
      -- If you're wondering about lsp vs treesitter, you can check out the wonderfully
      -- and elegantly composed help section, `:help lsp-vs-treesitter`

      --  This function gets run when an LSP attaches to a particular buffer.
      --    That is to say, every time a new file is opened that is associated with
      --    an lsp (for example, opening `main.rs` is associated with `rust_analyzer`) this
      --    function will be executed to configure the current buffer
      vim.api.nvim_create_autocmd('LspAttach', {
        group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
        callback = function(event)
          -- NOTE: Remember that Lua is a real programming language, and as such it is possible
          -- to define small helper and utility functions so you don't have to repeat yourself.
          --
          -- In this case, we create a function that lets us more easily define mappings specific
          -- for LSP related items. It sets the mode, buffer and description for us each time.
          local map = function(keys, func, desc, mode)
            mode = mode or 'n'
            vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
          end

          -- Rename the variable under your cursor.
          --  Most Language Servers support renaming across files, etc.
          map('grn', vim.lsp.buf.rename, '[R]e[n]ame')

          -- Execute a code action, usually your cursor needs to be on top of an error
          -- or a suggestion from your LSP for this to activate.
          map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })

          -- WARN: This is not Goto Definition, this is Goto Declaration.
          --  For example, in C this would take you to the header.
          map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

          -- The following two autocommands are used to highlight references of the
          -- word under your cursor when your cursor rests there for a little while.
          --    See `:help CursorHold` for information about when this is executed
          --
          -- When you move your cursor, the highlights will be cleared (the second autocommand).
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client:supports_method('textDocument/documentHighlight', event.buf) then
            local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
            vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.document_highlight,
            })

            vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
              buffer = event.buf,
              group = highlight_augroup,
              callback = vim.lsp.buf.clear_references,
            })

            vim.api.nvim_create_autocmd('LspDetach', {
              group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
              callback = function(event2)
                vim.lsp.buf.clear_references()
                vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
              end,
            })
          end

          -- The following code creates a keymap to toggle inlay hints in your
          -- code, if the language server you are using supports them
          --
          -- This may be unwanted, since they displace some of your code
          if client and client:supports_method('textDocument/inlayHint', event.buf) then
            map('<leader>th', function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf }) end, '[T]oggle Inlay [H]ints')
          end
        end,
      })

      -- Enable the following language servers
      --  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
      --  See `:help lsp-config` for information about keys and how to configure
      -- Resolve bazel workspace once (from nvim's cwd at startup).
      -- Used to point gopls at the bazel-aware packages driver.
      local bazel_root = vim.fs.root(vim.uv.cwd() or '.', { 'WORKSPACE', 'WORKSPACE.bazel', 'MODULE.bazel' })
      local gopls_env = {}
      local gopls_settings = {
        ['formatting.gofumpt'] = true,
        ['formatting.local'] = 'cloud.clouway.com',
        ['ui.completion.completionBudget'] = '500ms',
        ['ui.completion.usePlaceholders'] = true,
        -- Bare key (not 'ui.semanticTokens'): nvim-lspconfig's bundled gopls
        -- config sets `semanticTokens = true` by default. The dotted spelling
        -- is a *different* key that gopls flattens to the same option, so both
        -- reach gopls -> "duplicate value for semanticTokens". Using the bare
        -- key overrides lspconfig's default instead of colliding with it.
        semanticTokens = false,
        ['ui.codelenses'] = {
          gc_details = false,
          generate = false,
          regenerate_cgo = false,
          test = false,
          tidy = false,
          upgrade_dependency = false,
          vendor = false,
        },
        -- Inlay hints: not configured in helix; leave on for nvim QoL. Toggle off if noisy.
        hints = {
          assignVariableTypes = true,
          compositeLiteralFields = true,
          compositeLiteralTypes = true,
          constantValues = true,
          functionTypeParameters = true,
          parameterNames = true,
          rangeVariableTypes = true,
        },
      }
      if bazel_root then
        local driver = bazel_root .. '/tools/gopackagesdriver.sh'
        if vim.uv.fs_stat(driver) then gopls_env.GOPACKAGESDRIVER = driver end
        -- Prepend Homebrew's bin so `bazel` resolves to the bazelisk symlink, not
        -- /usr/local/bin/bazel (which is a raw bazel 9.x and ignores .bazelversion).
        gopls_env.PATH = '/opt/homebrew/bin:' .. (vim.env.PATH or '')
        -- GOROOT only if the bazel convenience symlink already exists in this checkout
        -- (bazel creates `bazel-<name>` per-worktree on first build; absent in fresh worktrees).
        local goroot = bazel_root .. '/bazel-monorepo/external/rules_go++go_sdk+main___download_0/'
        if vim.uv.fs_stat(goroot) then gopls_env.GOROOT = goroot end

        -- Bazel-only: mirror .helix/languages.toml so gopls sees the bazel monorepo correctly.
        -- These settings break non-Bazel projects (directoryFilters with '-' excludes everything),
        -- so they're scoped to Bazel workspaces only.
        gopls_settings['build.workspaceFiles'] = {
          '**/WORKSPACE',
          '**/WORKSPACE.bazel',
          '**/MODULE.bazel',
          '**/BUILD',
          '**/BUILD.bazel',
          '**/*.bzl',
          '**/*.bazel',
        }
        gopls_settings['build.directoryFilters'] = {
          '-',
          '+apps/accounts',
          '+apps/clouway',
          '+apps/politis',
          '+apps/toll',
          '+apps/fleerp',
          '+apps/platform',
          '+accounts',
          '+fleerp',
          '+libs/go',
          '+apis',
        }
      end

      ---@type table<string, vim.lsp.Config>
      local servers = {
        -- clangd = {},
        gopls = {
          cmd_env = gopls_env,
          settings = { gopls = gopls_settings },
        },
        -- pyright = {},
        rust_analyzer = {},
        zls = {}, -- Zig language server
        --
        -- Some languages (like typescript) have entire language plugins that can be useful:
        --    https://github.com/pmizio/typescript-tools.nvim
        --
        -- But for many setups, the LSP (`ts_ls`) will work just fine
        ts_ls = {},

        -- Protobuf: protols (pure-Rust LSP). Reads `.protols.toml` at the workspace
        -- root for `include_paths` so repo-root-relative imports resolve correctly
        -- in the bazel monorepo.
        protols = {},

        -- Markdown: marksman. Provides goto-def on `[label](file.md)` and
        -- `[label](#heading)`, find-references (backlinks), heading outline,
        -- and link-target completion.
        marksman = {},

        stylua = {}, -- Used to format Lua code
        templ = {}, -- templ language server

        -- Special Lua Config, as recommended by neovim help docs
        lua_ls = {
          on_init = function(client)
            client.server_capabilities.documentFormattingProvider = false -- Disable formatting (formatting is done by stylua)

            if client.workspace_folders then
              local path = client.workspace_folders[1].name
              if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then return end
            end

            client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
              runtime = {
                version = 'LuaJIT',
                path = { 'lua/?.lua', 'lua/?/init.lua' },
              },
              workspace = {
                checkThirdParty = false,
                -- NOTE: this is a lot slower and will cause issues when working on your own configuration.
                --  See https://github.com/neovim/nvim-lspconfig/issues/3189
                library = vim.tbl_extend('force', vim.api.nvim_get_runtime_file('', true), {
                  '${3rd}/luv/library',
                  '${3rd}/busted/library',
                }),
              },
            })
          end,
          ---@type lspconfig.settings.lua_ls
          settings = {
            Lua = {
              format = { enable = false }, -- Disable formatting (formatting is done by stylua)
            },
          },
        },
      }

      -- Ensure the servers and tools above are installed
      --
      -- To check the current status of installed tools and/or manually install
      -- other tools, you can run
      --    :Mason
      --
      -- You can press `g?` for help in this menu.
      local ensure_installed = vim.tbl_keys(servers or {})
      vim.list_extend(ensure_installed, {
        -- You can add other tools here that you want Mason to install
        'gofumpt',
        'goimports',
        'prettier',
        'eslint_d',
      })

      require('mason-tool-installer').setup { ensure_installed = ensure_installed }

      for name, server in pairs(servers) do
        vim.lsp.config(name, server)
        vim.lsp.enable(name)
      end
    end,
  },

  { -- Autoformat
    'stevearc/conform.nvim',
    event = { 'BufWritePre' },
    cmd = { 'ConformInfo' },
    keys = {
      {
        '<leader>f',
        function() require('conform').format { async = true } end,
        mode = '',
        desc = '[F]ormat buffer',
      },
    },
    ---@module 'conform'
    ---@type conform.setupOpts
    opts = {
      notify_on_error = false,
      format_on_save = function(bufnr)
        -- You can specify filetypes to autoformat on save here:
        local enabled_filetypes = {
          -- lua = true,
          -- python = true,
          zig = true,
          go = true,
          javascript = true,
          javascriptreact = true,
          typescript = true,
          typescriptreact = true,
          json = true,
          jsonc = true,
        }
        if enabled_filetypes[vim.bo[bufnr].filetype] then
          return { timeout_ms = 3000, lsp_format = 'never' }
        else
          return nil
        end
      end,
      default_format_opts = {
        lsp_format = 'fallback', -- Use external formatters if configured below, otherwise use LSP formatting. Set to `false` to disable LSP formatting entirely.
      },
      -- You can also specify external formatters in here.
      formatters_by_ft = {
        -- Go: gopls handles organize-imports via a BufWritePre autocmd (faster + bazel-aware
        -- via gopackagesdriver). conform just runs gofumpt for layout.
        go = { 'gofumpt' },
        zig = { 'zig fmt' },
        -- JS/TS: prettier first (style), then eslint_d --fix (simple-import-sort, etc.).
        -- Both resolve to project-local binaries via conform's executable lookup.
        javascript = { 'prettier', 'eslint_d' },
        javascriptreact = { 'prettier', 'eslint_d' },
        typescript = { 'prettier', 'eslint_d' },
        typescriptreact = { 'prettier', 'eslint_d' },
        json = { 'prettier' },
        jsonc = { 'prettier' },
      },
    },
  },

  { -- Autocompletion
    'saghen/blink.cmp',
    event = 'VimEnter',
    version = '1.*',
    dependencies = {
      -- Snippet Engine
      {
        'L3MON4D3/LuaSnip',
        version = '2.*',
        build = (function()
          -- Build Step is needed for regex support in snippets.
          -- This step is not supported in many windows environments.
          -- Remove the below condition to re-enable on windows.
          if vim.fn.has 'win32' == 1 or vim.fn.executable 'make' == 0 then return end
          return 'make install_jsregexp'
        end)(),
        dependencies = {
          -- `friendly-snippets` contains a variety of premade snippets.
          --    See the README about individual language/framework/plugin snippets:
          --    https://github.com/rafamadriz/friendly-snippets
          -- {
          --   'rafamadriz/friendly-snippets',
          --   config = function()
          --     require('luasnip.loaders.from_vscode').lazy_load()
          --   end,
          -- },
        },
        opts = {},
      },
    },
    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      keymap = {
        -- 'default' (recommended) for mappings similar to built-in completions
        --   <c-y> to accept ([y]es) the completion.
        --    This will auto-import if your LSP supports it.
        --    This will expand snippets if the LSP sent a snippet.
        -- 'super-tab' for tab to accept
        -- 'enter' for enter to accept
        -- 'none' for no mappings
        --
        -- For an understanding of why the 'default' preset is recommended,
        -- you will need to read `:help ins-completion`
        --
        -- No, but seriously. Please read `:help ins-completion`, it is really good!
        --
        -- All presets have the following mappings:
        -- <tab>/<s-tab>: move to right/left of your snippet expansion
        -- <c-space>: Open menu or open docs if already open
        -- <c-n>/<c-p> or <up>/<down>: Select next/previous item
        -- <c-e>: Hide menu
        -- <c-k>: Toggle signature help
        --
        -- See :h blink-cmp-config-keymap for defining your own keymap
        preset = 'default',

        -- Where auto-show is off, make the ins-completion keys open the menu too, so
        -- <C-n> works from muscle memory instead of only <C-space>. `show` returns
        -- false when the menu is already open, so the next action in the list runs.
        ['<C-n>'] = { 'show', 'select_next', 'fallback_to_mappings' },
        ['<C-p>'] = { 'show', 'select_prev', 'fallback_to_mappings' },

        -- For more advanced Luasnip keymaps (e.g. selecting choice nodes, expansion) see:
        --    https://github.com/L3MON4D3/LuaSnip?tab=readme-ov-file#keymaps
      },

      appearance = {
        -- 'mono' (default) for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
        -- Adjusts spacing to ensure icons are aligned
        nerd_font_variant = 'mono',
      },

      completion = {
        -- The menu opens by itself only in the filetypes listed in
        -- `auto_show_filetypes`. Everywhere else you ask for it with <C-space>
        -- (or <C-n>/<C-p>), which keeps typing quiet.
        --
        -- The triggers stay at their defaults for every filetype, because blink
        -- has no per-filetype triggers: elsewhere the items are fetched but not
        -- shown, and <C-y> ignores a menu that is not on screen.
        trigger = {
          -- Asks the LSP in the background on InsertEnter, so the menu renders
          -- instantly.
          prefetch_on_insert = true,
        },
        menu = {
          auto_show = function(ctx)
            -- Languages still being learned, where seeing the options helps.
            local auto_show_filetypes = { zig = true }
            return auto_show_filetypes[vim.bo[ctx.bufnr].filetype] == true
          end,
          draw = {
            -- We add 'label_description' to the columns list
            columns = { 
              { 'label', 'label_description', gap = 1 },
              { 'kind_icon', 'kind', gap = 1 }
            },
          },
        },
        -- By default, you may press `<c-space>` to show the documentation.
        -- Optionally, set `auto_show = true` to show the documentation after a delay.
        documentation = { auto_show = true, auto_show_delay_ms = 500 },
      },

      sources = {
        default = { 'lsp', 'path', 'snippets', 'buffer' },
      },

      snippets = { preset = 'luasnip' },

      -- Blink.cmp includes an optional, recommended rust fuzzy matcher,
      -- which automatically downloads a prebuilt binary when enabled.
      --
      -- By default, we use the Lua implementation instead, but you may enable
      -- the rust implementation via `'prefer_rust_with_warning'`
      --
      -- See :h blink-cmp-config-fuzzy for more information
      fuzzy = { implementation = 'lua' },

      -- Shows a signature help window while you type arguments for a function
      signature = { enabled = true },
    },
  },

  { -- You can easily change to a different colorscheme.
    -- Change the name of the colorscheme plugin below, and then
    -- change the command in the config to whatever the name of that colorscheme is.
    --
    -- If you want to see what colorschemes are already installed, you can use `:Telescope colorscheme`.
    -- kitty (themes/catppuccin_macchiato.conf) and tmux use the same palette;
    -- switch all three together. Other candidates live in
    -- custom/plugins/colorschemes.lua.
    'catppuccin/nvim',
    name = 'catppuccin',
    priority = 1000, -- Make sure to load this before all the other start plugins.
    config = function()
      require('catppuccin').setup {
        flavour = 'macchiato',
        styles = { comments = {} }, -- upright comments; the default is italic
      }
      -- colors/classic-macchiato.lua: catppuccin with Vim's classic syntax
      -- coloring. `:colorscheme catppuccin-macchiato` shows the stock one.
      vim.cmd.colorscheme 'classic-macchiato'
    end,
  },

  -- Highlight todo, notes, etc in comments
  {
    'folke/todo-comments.nvim',
    event = 'VimEnter',
    dependencies = { 'nvim-lua/plenary.nvim' },
    ---@module 'todo-comments'
    ---@type TodoOptions
    ---@diagnostic disable-next-line: missing-fields
    opts = { signs = false },
  },

  { -- Collection of various small independent plugins/modules
    'nvim-mini/mini.nvim',
    config = function()
      -- Files support
      require('mini.files').setup()
      vim.keymap.set('n', '-', function()
        require('mini.files').open(vim.api.nvim_buf_get_name(0))
      end, { desc = 'Open mini.files at current file' })

      -- Better Around/Inside textobjects
      --
      -- Examples:
      --  - va)  - [V]isually select [A]round [)]paren
      --  - yiiq - [Y]ank [I]nside [I]+1 [Q]uote
      --  - ci'  - [C]hange [I]nside [']quote
      require('mini.ai').setup {
        -- NOTE: Avoid conflicts with the built-in incremental selection mappings on Neovim>=0.12 (see `:help treesitter-incremental-selection`)
        mappings = {
          around_next = 'aa',
          inside_next = 'ii',
        },
        n_lines = 500,
      }

      -- Add/delete/replace surroundings (brackets, quotes, etc.)
      --
      -- - saiw) - [S]urround [A]dd [I]nner [W]ord [)]Paren
      -- - sd'   - [S]urround [D]elete [']quotes
      -- - sr)'  - [S]urround [R]eplace [)] [']
      require('mini.surround').setup()

      -- Simple and easy statusline.
      --  You could remove this setup call if you don't like it,
      --  and try some other statusline plugin
      local statusline = require 'mini.statusline'
      -- set use_icons to true if you have a Nerd Font
      statusline.setup { use_icons = vim.g.have_nerd_font }

      -- You can configure sections in the statusline by overriding their
      -- default behavior. For example, here we set the section for
      -- cursor location to LINE:COLUMN
      ---@diagnostic disable-next-line: duplicate-set-field
      statusline.section_location = function() return '%2l:%-2v' end

      -- ... and there is more!
      --  Check out: https://github.com/nvim-mini/mini.nvim
    end,
  },

  { -- Highlight, edit, and navigate code
    'nvim-treesitter/nvim-treesitter',
    lazy = false,
    build = ':TSUpdate',
    branch = 'main',
    -- [[ Configure Treesitter ]] See `:help nvim-treesitter-intro`
    config = function()
      -- ensure basic parser are installed
      local parsers = { 'bash', 'c', 'diff', 'html', 'lua', 'luadoc', 'markdown', 'markdown_inline', 'query', 'vim', 'vimdoc', 'go', 'gomod', 'gowork', 'gosum', 'starlark', 'proto', 'yaml'}
      require('nvim-treesitter').install(parsers)

      ---@param buf integer
      ---@param language string
      local function treesitter_try_attach(buf, language)
        -- check if parser exists and load it
        if not vim.treesitter.language.add(language) then return end
        -- enables syntax highlighting and other treesitter features
        vim.treesitter.start(buf, language)

        -- enables treesitter based folds
        -- for more info on folds see `:help folds`
        -- vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
        -- vim.wo.foldmethod = 'expr'

        -- check if treesitter indentation is available for this language, and if so enable it
        -- in case there is no indent query, the indentexpr will fallback to the vim's built in one
        local has_indent_query = vim.treesitter.query.get(language, 'indents') ~= nil

        -- enables treesitter based indentation
        if has_indent_query then vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()" end
      end

      local available_parsers = require('nvim-treesitter').get_available()
      vim.api.nvim_create_autocmd('FileType', {
        callback = function(args)
          local buf, filetype = args.buf, args.match

          local language = vim.treesitter.language.get_lang(filetype)
          if not language then return end

          local installed_parsers = require('nvim-treesitter').get_installed 'parsers'

          if vim.tbl_contains(installed_parsers, language) then
            -- enable the parser if it is installed
            treesitter_try_attach(buf, language)
          elseif vim.tbl_contains(available_parsers, language) then
            -- if a parser is available in `nvim-treesitter` auto install it, and enable it after the installation is done
            require('nvim-treesitter').install(language):await(function() treesitter_try_attach(buf, language) end)
          else
            -- try to enable treesitter features in case the parser exists but is not available from `nvim-treesitter`
            treesitter_try_attach(buf, language)
          end
        end,
      })
    end,
  },

  -- The following comments only work if you have downloaded the kickstart repo, not just copy pasted the
  -- init.lua. If you want these files, they are in the repository, so you can just download them and
  -- place them in the correct locations.

  -- NOTE: Next step on your Neovim journey: Add/Configure additional plugins for Kickstart
  --
  --  Here are some example plugins that I've included in the Kickstart repository.
  --  Uncomment any of the lines below to enable them (you will need to restart nvim).
  --
  -- require 'kickstart.plugins.debug',
  -- require 'kickstart.plugins.indent_line',
  -- require 'kickstart.plugins.lint',
  -- require 'kickstart.plugins.autopairs',
  -- require 'kickstart.plugins.neo-tree',
  -- require 'kickstart.plugins.gitsigns', -- legacy Git-only example, not loaded

  -- NOTE: The import below can automatically add your own plugins, configuration, etc from `lua/custom/plugins/*.lua`
  --    This is the easiest way to modularize your config.
  --
  --  Uncomment the following line and add your plugins to `lua/custom/plugins/*.lua` to get going.
  { import = 'custom.plugins' },
  --
  -- For additional information with loading, sourcing and examples see `:help lazy.nvim-🔌-plugin-spec`
  -- Or use telescope!
  -- In normal mode type `<space>sh` then write `lazy.nvim-plugin`
  -- you can continue same window with `<space>sr` which resumes last telescope search
}, { ---@diagnostic disable-line: missing-fields
  ui = {
    -- If you are using a Nerd Font: set icons to an empty table which will use the
    -- default lazy.nvim defined Nerd Font icons, otherwise define a unicode icons table
    icons = vim.g.have_nerd_font and {} or {
      cmd = '⌘',
      config = '🛠',
      event = '📅',
      ft = '📂',
      init = '⚙',
      keys = '🗝',
      plugin = '🔌',
      runtime = '💻',
      require = '🌙',
      source = '📄',
      start = '🚀',
      task = '📌',
      lazy = '💤 ',
    },
  },
})

-- The line beneath this is called `modeline`. See `:help modeline`
-- vim: ts=2 sts=2 sw=2 et
