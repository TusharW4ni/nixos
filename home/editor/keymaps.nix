# Global Neovim keymaps (plugin-specific keymaps live beside their plugin in plugins.nix).
{ ... }: {
  programs.nixvim.keymaps = [
    # --- Notes (obsidian.nvim) ---
    { mode = "n"; key = "<leader>ob"; action = "<cmd>Obsidian backlinks<cr>"; options.desc = "Obsidian backlinks"; }
    { mode = "n"; key = "<leader>on"; action = "<cmd>Obsidian new<cr>"; options.desc = "Obsidian new note"; }
    { mode = "n"; key = "<leader>os"; action = "<cmd>Obsidian quick_switch<cr>"; options.desc = "Obsidian quick switch"; }

    # --- Terminals (toggleterm) ---
    {
      mode = "n";
      key = "<leader>tt";
      action.__raw = ''
        function()
          if #require("toggleterm.terminal").get_all() == 0 then
            vim.cmd("ToggleTerm")
          else
            vim.cmd("ToggleTermToggleAll!")
          end
        end
      '';
      options.desc = "Toggle terminals";
    }
    { mode = "n"; key = "<leader>ts"; action = "<cmd>TermNew<cr>"; options.desc = "New terminal (side by side)"; }
    {
      mode = "n";
      key = "<leader>tq";
      action.__raw = ''
        function()
          local terms = require("toggleterm.terminal")
          local id = terms.get_focused_id()
          if id then terms.get(id):shutdown() end
        end
      '';
      options.desc = "Close focused terminal";
    }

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
  }) [ "h" "j" "k" "l" ];
}
