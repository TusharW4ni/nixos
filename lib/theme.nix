# Single source of truth for the pure-black desktop palette, typography, and
# Waybar real-time signal numbers. Imported by Home Manager modules so colors,
# fonts, and signal IDs never drift across Waybar, Vicinae, Ghostty, Yazi,
# Hyprlock, Herdr, and scripts.
{
  colors = {
    bg = "#000000";          # Pure black base surface
    bgDim = "#121212";       # Subtle elevated / inactive surface
    bgSelection = "#1c1c1c"; # Active row / selection / inactive border
    border = "#262626";      # Outer window / panel borders
    borderSubtle = "#333333";# Card / tooltip borders
    muted = "#5c5c5c";       # Active border / dim icons / placeholders
    fgMuted = "#a0a0a0";     # Secondary muted text
    fg = "#e6e6e6";          # Primary foreground text
    fgBright = "#ffffff";    # High-contrast active foreground
    warn = "#f5a524";        # Amber: warning, DND, syncing, submap
    crit = "#ff8080";        # Red: critical, error, down, live mic/rec
  };

  # Strip leading '#' for tools that take bare hex (rgb(...), imv).
  hex = c: builtins.substring 1 6 c;

  fonts = {
    ui = "Atkinson Hyperlegible Next";
    mono = "JetBrains Mono";
    icons = "lucide";
  };

  cursor = {
    name = "capitaine-cursors-white";
    size = 24;
  };

  # Waybar RTMIN+<N> refresh signals shared across Quickshell, scripts, and hub.
  waybarSignals = {
    notifications = 8; # quickshell/shell.qml -> waybar custom/notif
    mic = 9;           # scripts/mic.sh       -> waybar custom/mic
    services = 10;     # hub/hub.sh           -> waybar custom/{tailscale,syncthing,docker,gdrive}
  };
}
