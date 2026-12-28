# Global Neovim keymaps (plugin-specific keymaps live beside their plugin in plugins.nix).
{ ... }: {
  programs.nixvim.keymaps = [
    # --- Notes (obsidian.nvim) ---
    { mode = "n"; key = "<leader>ob"; action = "<cmd>Obsidian backlinks<cr>"; options.desc = "Obsidian backlinks"; }
    { mode = "n"; key = "<leader>on"; action = "<cmd>Obsidian new<cr>"; options.desc = "Obsidian new note"; }
    { mode = "n"; key = "<leader>os"; action = "<cmd>Obsidian quick_switch<cr>"; options.desc = "Obsidian quick switch"; }

    # --- Terminals (mux: terminals are ordinary windows, see mux.lua) ---
    { mode = "n"; key = "<leader>tt"; action = "<cmd>MuxTerm<cr>"; options.desc = "New terminal (current window)"; }
    { mode = "n"; key = "<leader>ts"; action = "<cmd>MuxTermSplit<cr>"; options.desc = "New terminal (split below)"; }
    { mode = "n"; key = "<leader>tv"; action = "<cmd>MuxTermVSplit<cr>"; options.desc = "New terminal (vsplit right)"; }
    { mode = "n"; key = "<leader>tT"; action = "<cmd>MuxTermTab<cr>"; options.desc = "New terminal (new tab)"; }
    { mode = "n"; key = "<leader>tl"; action = "<cmd>MuxTermPick<cr>"; options.desc = "Pick terminal"; }
    { mode = "n"; key = "<leader>tr"; action = "<cmd>MuxTermRename<cr>"; options.desc = "Rename terminal"; }
    { mode = "n"; key = "<leader>tq"; action = "<cmd>MuxTermKill<cr>"; options.desc = "Kill current terminal"; }
    { mode = "n"; key = "<leader>tz"; action = "<cmd>MuxZoom<cr>"; options.desc = "Toggle zoom window"; }
    # --- Workspaces (tabs) ---
    { mode = "n"; key = "<leader>t]"; action = "<cmd>tabnext<cr>"; options.desc = "Next tab"; }
    { mode = "n"; key = "<leader>t["; action = "<cmd>tabprevious<cr>"; options.desc = "Previous tab"; }
    { mode = "n"; key = "<leader>tc"; action = "<cmd>MuxTabClose<cr>"; options.desc = "Close tab"; }

    # --- Pane resizing ---
    { mode = "n"; key = "<C-Up>"; action = "<cmd>resize +2<cr>"; options.desc = "Increase pane height"; }
    { mode = "n"; key = "<C-Down>"; action = "<cmd>resize -2<cr>"; options.desc = "Decrease pane height"; }
    { mode = "n"; key = "<C-Left>"; action = "<cmd>vertical resize -2<cr>"; options.desc = "Decrease pane width"; }
    { mode = "n"; key = "<C-Right>"; action = "<cmd>vertical resize +2<cr>"; options.desc = "Increase pane width"; }

    # --- Explorer, formatting, help, search ---
    { mode = "n"; key = "-"; action = "<cmd>Oil<cr>"; options.desc = "Open parent directory (oil)"; }
    {
      mode = [ "n" "v" ];
      key = "<leader>cf";
      action.__raw = "function() require('conform').format({ async = true, lsp_format = 'fallback' }) end";
      options.desc = "Format buffer";
    }
    {
      mode = "n";
      key = "<leader>?";
      action.__raw = "function() require('which-key').show({ global = false }) end";
      options.desc = "Buffer local keymaps";
    }
    { mode = "n"; key = "<Esc>"; action = "<cmd>nohlsearch<CR>"; options.desc = "Clear search highlight"; }
  ]
  # C-h/j/k/l window navigation in normal + terminal modes.
  ++ map (dir: {
    mode = "n";
    key = "<C-${dir}>";
    action = "<C-w>${dir}";
    options.desc = "Window ${dir}";
  }) [ "h" "j" "k" "l" ]
  ++ map (dir: {
    mode = "t";
    key = "<C-${dir}>";
    action = "<C-\\><C-n><C-w>${dir}";
    options.desc = "Window ${dir}";
  }) [ "h" "j" "k" "l" ]
  # Jump straight to window N. Normal mode only: in terminal mode <C-w> must
  # stay available to the shell (word-delete), so double-Esc first.
  ++ map (n: {
    mode = "n";
    key = "<C-w>${toString n}";
    action = "<cmd>MuxJump ${toString n}<cr>";
    options.desc = "Jump to window ${toString n}";
  }) [ 1 2 3 4 5 6 7 8 9 ]
  # Swap current window's buffer with window N.
  ++ map (n: {
    mode = "n";
    key = "<leader>s${toString n}";
    action = "<cmd>MuxSwap ${toString n}<cr>";
    options.desc = "Swap with window ${toString n}";
  }) [ 1 2 3 4 5 6 7 8 9 ]
  # Jump to tab/workspace N.
  ++ map (n: {
    mode = "n";
    key = "<leader>t${toString n}";
    action = "<cmd>MuxTabJump ${toString n}<cr>";
    options.desc = "Go to tab ${toString n}";
  }) [ 1 2 3 4 5 6 7 8 9 ];
}
