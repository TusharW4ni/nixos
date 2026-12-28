# Sioyek PDF viewer: pure black palette from lib/theme.nix, dark mode on startup.
{ pkgs, theme, ... }:
let c = theme.colors;
in {
  home.packages = [ pkgs.sioyek ];

  # Sioyek reads overrides from ~/.config/sioyek/prefs_user.config and
  # keys_user.config; defaults ship in the package's share/ directory.
  xdg.configFile."sioyek/prefs_user.config".text = ''
    check_for_updates_on_startup 0

    # Dark mode (inverted colors) on launch; F8 toggles it back.
    startup_commands toggle_dark_mode

    # Pure black surfaces / light text matching the rest of the desktop.
    background_color 0 0 0
    dark_mode_background_color 0 0 0
    dark_mode_contrast 0.8
    text_highlight_color 0.96 0.65 0.14
    search_highlight_color 0.96 0.65 0.14
    page_separator_color 0.071 0.071 0.071

    # Status bar: black background, light text.
    status_bar_color 0 0 0
    status_bar_text_color 0.9 0.9 0.9

    # UI font matching the rest of the desktop.
    ui_font ${theme.fonts.mono}
    font_size 16

    # Open the tutorial the first time sioyek is started with no document.
    should_load_tutorial_when_no_other_file 1
  '';
}
