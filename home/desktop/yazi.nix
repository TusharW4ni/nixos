# yazi file explorer: Space opens full-screen quick look (`ql`), `i` toggles selection.
# Pure black palette from lib/theme.nix; avoids preloading ~/gdrive to prevent downloads.
{ pkgs, config, theme, ... }:
let
  c = theme.colors;
  gdrive = "${config.home.homeDirectory}/gdrive/**";
  ql = pkgs.writeShellApplication {
    name = "ql";
    runtimeInputs = with pkgs; [ file imv zathura mpv ];
    text = builtins.readFile ../scripts/ql.sh;
  };
in
{
  home.packages = [ ql ];

  # Auto-mount plugged-in drives at /run/media/<user>/<label> (`g m` in yazi).
  services.udiskie = { enable = true; tray = "never"; };

  programs.yazi = {
    enable = true; # shell wrapper `y` cds to the last directory on exit
    plugins.mime-ext = pkgs.yaziPlugins.mime-ext;
    # Guess file types from extensions instead of reading bytes on ~/gdrive.
    initLua = ''require("mime-ext"):setup()'';

    settings = {
      mgr = { show_hidden = true; sort_dir_first = true; };
      preview = { max_width = 1920; max_height = 1200; };
      plugin.prepend_preloaders = [{ url = gdrive; run = "noop"; }];
    };

    keymap.mgr.prepend_keymap = [
      { on = "<Space>"; run = "shell --orphan -- ql %h"; desc = "Quick look (full screen)"; }
      { on = "i"; run = [ "toggle" "arrow 1" ]; desc = "Toggle selection"; }
      { on = [ "g" "m" ]; run = "cd /run/media/${config.home.username}"; desc = "Go to mounted drives"; }
    ];

    theme = {
      app.overall.bg = c.bg;
      mgr = {
        cwd.fg = c.fg;
        border_style.fg = c.border;
      };
      indicator = {
        current = { bg = c.bgSelection; bold = true; };
        parent.bg = c.bgDim;
      };
      tabs = {
        active = { fg = c.bg; bg = c.fg; bold = true; };
        inactive = { fg = c.fgMuted; bg = c.bgDim; };
      };
      mode = {
        normal_main = { fg = c.bg; bg = c.fg; bold = true; };
        normal_alt = { fg = c.fg; bg = c.bgDim; };
        select_main = { fg = c.bg; bg = c.warn; bold = true; };
        select_alt = { fg = c.warn; bg = c.bgDim; };
        unset_main = { fg = c.bg; bg = c.crit; bold = true; };
        unset_alt = { fg = c.crit; bg = c.bgDim; };
      };
      status.progress_normal = { fg = c.fg; bg = c.bgDim; };
      which.border.fg = c.border;
    };
  };

  # Quick-look viewers, black and closable with Space or q.
  programs.imv = {
    enable = true;
    settings.options.background = theme.hex c.bg;
    settings.binds."<space>" = "quit";
  };
  programs.zathura = {
    enable = true;
    options = {
      default-bg = c.bg;
      statusbar-bg = c.bg;
      inputbar-bg = c.bg;
      completion-bg = c.bg;
      recolor = true; # Ctrl+R toggles
      recolor-keephue = true;
      recolor-lightcolor = c.bg;
      recolor-darkcolor = c.fg;
    };
    mappings."<Space>" = "quit";
  };
  programs.mpv = {
    enable = true;
    bindings.SPACE = "cycle pause";
  };
}
