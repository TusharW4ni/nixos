# Ghostty terminal: pure black palette from lib/theme.nix.
# JetBrains Mono, Nerd Font symbols, and emoji are built into Ghostty.
{ theme, ... }: {
  programs.ghostty = {
    enable = true;
    settings = {
      background = theme.colors.bg;
      foreground = theme.colors.fg;
      selection-background = theme.colors.border;
      selection-foreground = theme.colors.fgBright;
      cursor-style-blink = false;
      window-theme = "dark";
      window-decoration = "none";
      window-padding-x = 8;
      window-padding-y = 6;
      window-padding-balance = true;
      window-padding-color = "background";
      confirm-close-surface = false;
      # Ghostty's default ctrl+enter is toggle_fullscreen; hand it to apps (Claude, nvim).
      keybind = [ "ctrl+enter=unbind" ];
    };
  };
}
