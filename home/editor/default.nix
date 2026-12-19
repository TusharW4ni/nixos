# Neovim via Nixvim — split by concern so options, keymaps, plugins, and LSP/Lua
# can be read and edited independently.
{ pkgs, inputs, ... }: {
  imports = [
    inputs.nixvim.homeModules.nixvim
    ./keymaps.nix
    ./plugins.nix
    ./lsp.nix
  ];

  programs.nixvim = {
    enable = true;

    # Reuse system pkgs (useGlobalPkgs) instead of evaluating nixpkgs a second time.
    nixpkgs.useGlobalPackages = true;

    # No plugin uses Ruby or Python providers (Ruby alone is ~41 MiB).
    withRuby = false;
    withPython3 = false;

    # Cache compiled Lua modules (vim.loader). Measured startup 115 -> 86 ms.
    luaLoader.enable = true;

    # Runtime tools nvim shells out to (LSPs, formatters, snacks.image math/raster).
    extraPackages = with pkgs; [
      lua-language-server
      vue-language-server
      typescript-language-server
      nixd
      nixfmt
      stylua
      prettierd
      tectonic
      imagemagick
      ghostscript
    ];

    # vim.lsp.config/enable read default server definitions from nvim-lspconfig's lsp/ dir.
    extraPlugins = [ pkgs.vimPlugins.nvim-lspconfig ];

    globals.mapleader = " ";

    opts = {
      splitbelow = true;
      splitright = true;
      clipboard = "unnamedplus";
      laststatus = 3;
      statusline = "%#StatusLineFile#  %f ";
      number = true;
      relativenumber = true;
      expandtab = true;
      shiftwidth = 2;
      tabstop = 2;
      ignorecase = true;
      smartcase = true;
      termguicolors = true;
      undofile = true;
      scrolloff = 8;
      signcolumn = "yes";
    };

    # Nightly deprecates vim.F.if_nil (removed in 0.15); toggleterm/telescope still call it.
    # ponytail: drop once those plugins switch to vim.nonnil.
    extraConfigLuaPre = "vim.F.if_nil = vim.nonnil";

    diagnostic.settings.virtual_text = true;

    autoCmd = [
      # Reload buffers edited on disk while nvim keeps focus (agents/treechat).
      {
        event = [ "BufEnter" "CursorHold" "TermLeave" ];
        callback.__raw = ''
          function()
            if vim.fn.getcmdwintype() == "" then vim.cmd.checktime() end
          end
        '';
      }
      {
        event = "FileType";
        pattern = [ "csv" "tsv" ];
        command = "CsvViewEnable";
      }
    ];

    highlight = {
      StatusLine.bg = "NONE";
      StatusLineFile = { fg = "#c0caf5"; bg = "NONE"; };
    };
  };
}
