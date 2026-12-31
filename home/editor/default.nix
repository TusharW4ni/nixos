# Neovim, plain Lua. Nix installs the editor; the config lives in ./lua, linked
# straight from this checkout, so edits apply on the next nvim start (no rebuild).
# The previous Nixvim config is kept in ../editor.bak.
{ config, ... }: {
  programs.neovim = {
    enable = true;
    initLua = ''require("config")'';
  };

  xdg.configFile."nvim/lua".source =
    config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/nixos-config/home/editor/lua";
}
