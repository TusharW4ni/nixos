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
      # Hand these Ghostty defaults to the app in the terminal.
      keybind = [
        "ctrl+enter=unbind" # toggle_fullscreen; Claude, nvim
        "ctrl+tab=unbind" # next_tab (still on ctrl+page_down); terminal-browser
        "ctrl+shift+i=unbind" # inspector; terminal-browser devtools
      ];
    };
  };
}
