# Neovim via Nixvim — split by concern so options, keymaps, plugins, and LSP/Lua
# can be read and edited independently.
{ pkgs, inputs, theme, ... }:
let
  # Shell helper package for the mux terminal bridge (see mux-helper.sh): one
  # bash script symlinked under each command name (e, s, vs, t, vw, ...).
  muxHelperNames = [ "e" "s" "vs" "t" "vw" "vws" "vwp" "vc" "vp" "vcd" "vpwd" "mux-edit" ];
  muxTool = pkgs.writeShellApplication {
    name = "mux";
    runtimeInputs = with pkgs; [ coreutils neovim-remote ];
    text = builtins.readFile ./mux-helper.sh;
  };
  muxHelpers = pkgs.runCommand "mux-helpers" { } ''
    mkdir -p $out/bin
    ln -s ${muxTool}/bin/mux $out/bin/mux
    ${pkgs.lib.concatMapStringsSep "\n" (name: "ln -s mux $out/bin/${name}") muxHelperNames}
  '';
in {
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
      neovim-remote # nvr --remote-wait for mux-edit ($EDITOR inside terminals)
    ];

    # vim.lsp.config/enable read default server definitions from nvim-lspconfig's lsp/ dir.
    extraPlugins = [ pkgs.vimPlugins.nvim-lspconfig ];

    globals.mapleader = " ";
    # Prepended to PATH inside nvim + set as $EDITOR by mux.lua.
    globals.mux_helper_dir = "${muxHelpers}/bin";

    opts = {
      splitbelow = true;
      splitright = true;
      clipboard = "unnamedplus";
      # 2 (not 3): mux prints the window number in every window's statusline.
      laststatus = 2;
      statusline = "%#StatusLineWin# W:%{v:lua.MuxWinNumber()} %#StatusLineFile# %{v:lua.MuxLabel()} ";
      tabline = "%!v:lua.MuxTabline()";
      # Low enough that a single <Esc> in a terminal reaches the program quickly,
      # while <Esc><Esc> still exits terminal mode (mux.lua).
      timeoutlen = 300;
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

    # Nightly deprecates vim.F.if_nil (removed in 0.15); telescope still calls it.
    # ponytail: drop once those plugins switch to vim.nonnil.
    extraConfigLuaPre = "vim.F.if_nil = vim.nonnil";

    # Neovim-as-multiplexer UX (terminals as windows, <Esc><Esc>, statusline helpers)
    # + pure-black theme. The palette comes from lib/theme.nix so nvim matches Ghostty.
    extraConfigLua = ''
      vim.g.mux_palette = vim.json.decode([[${builtins.toJSON theme.colors}]])
      ${builtins.readFile ./theme.lua}
      ${builtins.readFile ./mux.lua}
    '';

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

  };
}
