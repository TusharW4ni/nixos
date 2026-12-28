# Sioyek PDF viewer: pure black palette from lib/theme.nix, dark mode on startup.
{ pkgs, theme, ... }:
let c = theme.colors;
in {
  home.packages = [ pkgs.sioyek ];

  # PDFs open in Sioyek by default. Keep the rest of the previous imperative
  # ~/.config/mimeapps.list defaults alongside it.
  xdg.mimeApps = {
    enable = true;
    associations.added = {
      "x-scheme-handler/http" = "google-chrome.desktop";
      "x-scheme-handler/https" = "google-chrome.desktop";
      "text/html" = "google-chrome.desktop";
      "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
      "x-scheme-handler/heroic" = [
        "com.heroicgameslauncher.hgl.desktop"
        "heroic.desktop"
      ];
    };
    defaultApplications = {
      "application/pdf" = "sioyek.desktop";
      "video/mp4" = "mpv.desktop";
      "video/webm" = "mpv.desktop";
      "video/x-matroska" = "mpv.desktop";
      "video/quicktime" = "mpv.desktop";
      "video/x-msvideo" = "mpv.desktop";
      "video/mpeg" = "mpv.desktop";
      "video/ogg" = "mpv.desktop";
      "video/x-flv" = "mpv.desktop";
      "video/3gpp" = "mpv.desktop";
      "video/x-ms-wmv" = "mpv.desktop";
      "video/x-m4v" = "mpv.desktop";
      "x-scheme-handler/http" = "google-chrome.desktop";
      "x-scheme-handler/https" = "google-chrome.desktop";
      "text/html" = "google-chrome.desktop";
      "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
      "x-scheme-handler/heroic" = "com.heroicgameslauncher.hgl.desktop";
      "x-scheme-handler/slack" = "slack.desktop";
    };
  };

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
