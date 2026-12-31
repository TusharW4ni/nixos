-- mux.lua — Neovim-as-multiplexer UX: terminals as first-class windows.
-- Loaded from default.nix via extraConfigLua, so everything here runs at startup
-- after plugin configs. Global keymaps that just call these commands live in
-- keymaps.nix; buffer-local terminal mappings are installed on TermOpen.
--
-- Commands:
--   :MuxTerm [cmd]         new terminal in current window (or focus existing terminal buffer)
--   :MuxTermSplit [cmd]    new terminal in horizontal split (below)
--   :MuxTermVSplit [cmd]   new terminal in vertical split (right)
--   :MuxTermTab [cmd]      new terminal in a new tab
--   :MuxTermPick            pick a live terminal (visible or hidden)
--   :MuxTermRename [name]   rename current terminal (prompts if no name)
--   :MuxTermKill            kill current terminal buffer + job
--   :MuxJump <n>            jump to window number n (tab-local)
--   :MuxSwap <n>            swap current window's buffer with window n's
--   :MuxZoom                toggle maximize current window (tmux-like zoom)
--   :MuxTabJump <n>         jump to tab/workspace n
--   :MuxTabClose            close current tab/workspace (terminal jobs survive hidden)
--
-- Shell bridge: inside a Neovim terminal, $NVIM points back at this server.
-- The helper binaries (mux-helper.sh installed under the name of each command:
-- e, s, vs, t, vw, vws, vwp, vc, vp, vcd, vpwd, mux-edit) call
--   nvim --server "$NVIM" --remote-expr "MuxRemote('<op>', [...])"
-- which dispatches into _G.MuxRemote below. No nvr needed except $EDITOR
-- (mux-edit uses `nvr --remote-wait` so blocking editors like git commit work).

local M = {}

-- Make the helper commands and $EDITOR available to terminal shells.
-- mux_helper_dir is set from default.nix (Nix builds the helper package).
local helper_dir = vim.g.mux_helper_dir
if type(helper_dir) == "string" and helper_dir ~= "" then
  local path = vim.env.PATH or ""
  if not path:find(helper_dir, 1, true) then
    vim.env.PATH = helper_dir .. ":" .. path
  end
  vim.env.EDITOR = helper_dir .. "/mux-edit"
  vim.env.VISUAL = helper_dir .. "/mux-edit"
end

local function notify(msg, level)
  vim.notify("mux: " .. msg, level or vim.log.levels.INFO)
end

local function terminal_bufs()
  local out = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" then
      out[#out + 1] = buf
    end
  end
  return out
end

local function window_for_buf(buf)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(win) == buf then
      return win
    end
  end
end

local function window_by_number(n)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_get_number(win) == n then
      return win
    end
  end
end

-- Default terminal name: cwd basename, deduplicated ("p", "p-2", ...).
-- Also used as the statusline label so terminals are distinguishable at a glance.
local function unique_term_name()
  local cwd = vim.fn.getcwd()
  local base = vim.fn.fnamemodify(cwd, ":t")
  if base == "" then
    base = cwd
  end
  local used = {}
  for _, buf in ipairs(terminal_bufs()) do
    local name = vim.b[buf].mux_name
    if name then
      used[name] = true
    end
  end
  local name, i = base, 1
  while used[name] do
    i = i + 1
    name = base .. "-" .. i
  end
  return name
end

function M.open(how, args)
  local cmd = args and vim.trim(args) or ""
  if cmd == "" then
    cmd = nil
  end

  if how == "current" then
    if vim.bo.buftype == "terminal" then
      vim.cmd("startinsert")
      return
    end
  elseif how == "split" then
    vim.cmd("split")
  elseif how == "vsplit" then
    vim.cmd("vsplit")
  elseif how == "tab" then
    vim.cmd("tabnew")
  end

  if cmd then
    -- :terminal runs cmd directly (no shell); wrap in $SHELL -c so
    -- `:MuxTerm ls | wc -l` and other shell syntax behave as expected.
    vim.cmd.terminal({ vim.o.shell, "-c", cmd })
  else
    vim.cmd.terminal()
  end
end

function M.pick()
  local bufs = terminal_bufs()
  if #bufs == 0 then
    notify("no terminals", vim.log.levels.WARN)
    return
  end
  table.sort(bufs, function(a, b)
    return (vim.b[a].mux_name or "") < (vim.b[b].mux_name or "")
  end)
  local items = {}
  for _, buf in ipairs(bufs) do
    local name = vim.b[buf].mux_name or ("term " .. buf)
    local where = "hidden"
    local win = window_for_buf(buf)
    if win then
      local tabno = vim.api.nvim_tabpage_get_number(vim.api.nvim_win_get_tabpage(win))
      where = string.format("tab %d, win %d", tabno, vim.api.nvim_win_get_number(win))
    end
    items[#items + 1] = { buf = buf, label = string.format("%-20s %s", name, where) }
  end
  vim.ui.select(items, {
    prompt = "Terminals",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if not choice then
      return
    end
    local win = window_for_buf(choice.buf)
    if win then
      local tab = vim.api.nvim_win_get_tabpage(win)
      if vim.api.nvim_get_current_tabpage() ~= tab then
        vim.api.nvim_set_current_tabpage(tab)
      end
      vim.api.nvim_set_current_win(win)
    else
      -- Hidden terminal: bring it back in a split; WinEnter auto-enters terminal mode.
      vim.cmd("sbuffer " .. choice.buf)
    end
  end)
end

function M.rename(args)
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= "terminal" then
    notify("current buffer is not a terminal", vim.log.levels.WARN)
    return
  end
  local name = args and vim.trim(args) or ""
  if name ~= "" then
    vim.b[buf].mux_name = name
    vim.cmd("redrawstatus")
    return
  end
  vim.ui.input({ prompt = "Terminal name: ", default = vim.b[buf].mux_name or "" }, function(input)
    if input and input ~= "" then
      vim.b[buf].mux_name = input
      vim.cmd("redrawstatus")
    end
  end)
end

function M.kill()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= "terminal" then
    notify("current buffer is not a terminal", vim.log.levels.WARN)
    return
  end
  vim.api.nvim_buf_delete(buf, { force = true })
end

function M.jump(n)
  local win = window_by_number(n)
  if win then
    vim.api.nvim_set_current_win(win)
  end
end

function M.swap(n)
  local cur = vim.api.nvim_get_current_win()
  local target = window_by_number(n)
  if not target or target == cur then
    return
  end
  local a = vim.api.nvim_win_get_buf(cur)
  local b = vim.api.nvim_win_get_buf(target)
  vim.api.nvim_win_set_buf(cur, b)
  vim.api.nvim_win_set_buf(target, a)
end

function M.tab_jump(n)
  local tabs = vim.api.nvim_list_tabpages()
  if tabs[n] then
    vim.api.nvim_set_current_tabpage(tabs[n])
  end
end

function M.tab_close()
  if #vim.api.nvim_list_tabpages() <= 1 then
    notify("only one tab open — use :q to close the window", vim.log.levels.WARN)
    return
  end
  vim.cmd("tabclose")
end

-- tmux-style zoom: toggle current window to fill the tab, then restore sizes.
local zoom_state = nil

function M.zoom()
  local win = vim.api.nvim_get_current_win()
  if #vim.api.nvim_tabpage_list_wins(0) <= 1 then
    notify("only one window in this tab — split first (<leader>ts / <leader>tv)", vim.log.levels.WARN)
    return
  end
  if zoom_state and zoom_state.win == win and vim.api.nvim_win_is_valid(win) then
    local restored = false
    if zoom_state.restore and zoom_state.restore ~= "" then
      restored = pcall(vim.cmd, zoom_state.restore)
    end
    if not restored then
      pcall(vim.cmd, "wincmd =")
    end
    zoom_state = nil
    return
  end
  zoom_state = { win = win, restore = vim.fn.winrestcmd() }
  vim.cmd("wincmd _")
  vim.cmd("wincmd |")
end

-- Remote bridge: called from shell helpers via `nvim --server $NVIM --remote-expr`.
-- Paths/content arrive base64-encoded to sidestep Vimscript quoting entirely.
local function unbase64(s)
  if s == nil or s == "" then
    return ""
  end
  return vim.base64.decode(s)
end

function M.remote_open(how, path)
  local esc = vim.fn.fnameescape(path)
  local cmds = {
    current = "edit " .. esc,
    split = "split " .. esc,
    vsplit = "vsplit " .. esc,
    tab = "tabedit " .. esc,
  }
  local cmd = cmds[how]
  if not cmd then
    return "mux: unknown open mode " .. tostring(how)
  end
  local ok, err = pcall(vim.cmd, cmd)
  if not ok then
    return tostring(err)
  end
  return ""
end

function M.remote_open_win(n, split, path)
  local win = n and window_by_number(n) or nil
  if not win then
    return "mux: no window " .. tostring(n)
  end
  local esc = vim.fn.fnameescape(path)
  local ok, err = pcall(vim.api.nvim_win_call, win, function()
    if split then
      vim.cmd("split " .. esc)
    else
      vim.cmd("edit " .. esc)
    end
  end)
  if not ok then
    return tostring(err)
  end
  return ""
end

function M.remote_stdin(n, split, text)
  local win = n and window_by_number(n) or nil
  if not win then
    return "mux: no window " .. tostring(n)
  end
  local lines = vim.split(text, "\n", { plain = true })
  if #lines > 0 and lines[#lines] == "" then
    table.remove(lines)
  end
  local buf = vim.api.nvim_create_buf(true, false)
  vim.bo[buf].bufhidden = "hide"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false
  local ok, err = pcall(function()
    local target = win
    if split then
      local newwin
      vim.api.nvim_win_call(win, function()
        vim.cmd("split")
        newwin = vim.api.nvim_get_current_win()
      end)
      target = newwin or win
    end
    vim.api.nvim_win_set_buf(target, buf)
  end)
  if not ok then
    return tostring(err)
  end
  return ""
end

function M.remote_get_text(n)
  local win = n and window_by_number(n) or nil
  if not win then
    error("mux: no window " .. tostring(n))
  end
  local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
  return table.concat(lines, "\n") .. "\n"
end

function M.remote_vc(reg, text)
  vim.fn.setreg(reg ~= "" and reg or '"', text)
end

function M.remote_vp(reg)
  return vim.fn.getreg(reg ~= "" and reg or '"')
end

function M.remote_vcd(path)
  local ok, err = pcall(vim.cmd.cd, vim.fn.fnameescape(path))
  if not ok then
    return "mux: " .. tostring(err)
  end
  return ""
end

function _G.MuxRemote(op, args)
  args = args or {}
  if op == "open" then
    return M.remote_open(args[1], unbase64(args[2]))
  elseif op == "open_win" then
    return M.remote_open_win(tonumber(args[1]), false, unbase64(args[2]))
  elseif op == "split_win" then
    return M.remote_open_win(tonumber(args[1]), true, unbase64(args[2]))
  elseif op == "open_stdin" then
    return M.remote_stdin(tonumber(args[1]), false, unbase64(args[2]))
  elseif op == "split_stdin" then
    return M.remote_stdin(tonumber(args[1]), true, unbase64(args[2]))
  elseif op == "get_text" then
    return M.remote_get_text(tonumber(args[1]))
  elseif op == "vc" then
    M.remote_vc(args[1], unbase64(args[2]))
    return ""
  elseif op == "vp" then
    return M.remote_vp(args[1])
  elseif op == "vcd" then
    return M.remote_vcd(unbase64(args[1]))
  elseif op == "vpwd" then
    return vim.fn.getcwd()
  end
  return "mux: unknown op " .. tostring(op)
end

-- Statusline expression helpers (used by 'statusline' in default.nix).
-- vim.g.statusline_winid is the window currently being drawn.
function _G.MuxWinNumber()
  local win = vim.g.statusline_winid
  if win and vim.api.nvim_win_is_valid(win) then
    return vim.api.nvim_win_get_number(win)
  end
  return vim.fn.winnr()
end

function _G.MuxLabel()
  local win = vim.g.statusline_winid
  local buf
  if win and vim.api.nvim_win_is_valid(win) then
    buf = vim.api.nvim_win_get_buf(win)
  else
    buf = vim.api.nvim_get_current_buf()
  end
  if vim.bo[buf].buftype == "terminal" then
    return "term: " .. (vim.b[buf].mux_name or "term")
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then
    return "[No Name]"
  end
  local label = vim.fn.fnamemodify(name, ":~:.")
  if vim.bo[buf].modified then
    label = label .. " [+]"
  end
  return label
end

-- Custom tabline: same labels as the statusline (term: <name>, filename)
-- instead of Neovim's raw term:// URIs. Used via 'tabline' in default.nix.
local function buf_label(buf)
  if vim.bo[buf].buftype == "terminal" then
    return "term: " .. (vim.b[buf].mux_name or "term")
  end
  local name = vim.api.nvim_buf_get_name(buf)
  local label
  if name == "" then
    label = "[No Name]"
  else
    label = vim.fn.fnamemodify(name, ":t")
  end
  if vim.bo[buf].modified then
    label = label .. " [+]"
  end
  return label
end

function _G.MuxTabline()
  local parts = {}
  local cur = vim.api.nvim_get_current_tabpage()
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local n = vim.api.nvim_tabpage_get_number(tab)
    local win = vim.api.nvim_tabpage_get_win(tab)
    local label = buf_label(vim.api.nvim_win_get_buf(win)):gsub("%%", "%%%%")
    local hl = tab == cur and "%#TabLineSel#" or "%#TabLine#"
    -- %N T ... %T makes the whole tab clickable.
    parts[#parts + 1] = string.format("%s%%%dT %d %s %%T", hl, n, n, label)
  end
  return table.concat(parts) .. "%#TabLineFill#%="
end

-- Autocmds {{{
local group = vim.api.nvim_create_augroup("Mux", { clear = true })

vim.api.nvim_create_autocmd("TermOpen", {
  group = group,
  callback = function(ev)
    local buf = ev.buf
    -- Keep the terminal process alive when its window is hidden/closed.
    vim.bo[buf].bufhidden = "hide"
    if not vim.b[buf].mux_name then
      vim.b[buf].mux_name = unique_term_name()
    end
    -- Double-Esc exits terminal mode instead of <C-\><C-n>.
    -- A single Esc still reaches the terminal after 'timeoutlen' (300ms).
    vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", {
      buffer = buf,
      silent = true,
      desc = "Exit terminal mode",
    })
  end,
})

-- Entering a terminal window from another window drops straight into the shell.
vim.api.nvim_create_autocmd("WinEnter", {
  group = group,
  callback = function()
    if vim.bo.buftype == "terminal" and vim.fn.mode() == "n" and vim.fn.getcmdwintype() == "" then
      vim.cmd("startinsert")
    end
  end,
})
-- }}}

-- Commands {{{
vim.api.nvim_create_user_command("MuxTerm", function(o)
  M.open("current", o.args)
end, { nargs = "*", desc = "New terminal in current window" })

vim.api.nvim_create_user_command("MuxTermSplit", function(o)
  M.open("split", o.args)
end, { nargs = "*", desc = "New terminal in horizontal split" })

vim.api.nvim_create_user_command("MuxTermVSplit", function(o)
  M.open("vsplit", o.args)
end, { nargs = "*", desc = "New terminal in vertical split" })

vim.api.nvim_create_user_command("MuxTermTab", function(o)
  M.open("tab", o.args)
end, { nargs = "*", desc = "New terminal in new tab" })

vim.api.nvim_create_user_command("MuxTermPick", M.pick, { desc = "Pick a terminal" })

vim.api.nvim_create_user_command("MuxTermRename", function(o)
  M.rename(o.args)
end, { nargs = "*", desc = "Rename current terminal" })

vim.api.nvim_create_user_command("MuxTermKill", M.kill, { desc = "Kill current terminal" })

vim.api.nvim_create_user_command("MuxJump", function(o)
  local n = tonumber(o.args)
  if n then
    M.jump(n)
  end
end, { nargs = 1, desc = "Jump to window number" })

vim.api.nvim_create_user_command("MuxSwap", function(o)
  local n = tonumber(o.args)
  if n then
    M.swap(n)
  end
end, { nargs = 1, desc = "Swap buffer with window number" })

vim.api.nvim_create_user_command("MuxZoom", M.zoom, { desc = "Toggle zoom current window" })

vim.api.nvim_create_user_command("MuxTabJump", function(o)
  local n = tonumber(o.args)
  if n then
    M.tab_jump(n)
  end
end, { nargs = 1, desc = "Jump to tab number" })

vim.api.nvim_create_user_command("MuxTabClose", M.tab_close, { desc = "Close current tab" })

-- Vimscript entry point for --remote-expr from shell helpers.
vim.api.nvim_exec2([[
  function! MuxRemote(op, ...) abort
    return luaeval('_G.MuxRemote(_A[1], _A[2])', [a:op, a:000])
  endfunction
]], { output = false })
-- }}}
