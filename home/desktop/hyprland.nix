# Hyprland Home Manager config: Wayland tool belt, screenrec script, cursor,
# xdph portal settings, and Lua config entry (home/hypr/main.lua).
# System-level enable lives in modules/desktop/hyprland.nix.
{ pkgs, theme, ... }:
let
  # Toggle screen recording (`screenrec region|monitor|status`).
  screenrec = pkgs.writeShellScriptBin "screenrec" ''
    if pid=$(pgrep -xo wf-recorder); then
      if [ "$1" = status ]; then
        echo "● REC $(ps -o etime= -p "$pid" | tr -d ' ')"
      else
        pkill -INT -x wf-recorder
      fi
      exit 0
    fi
    [ "$1" = status ] && exit 0

    mkdir -p ~/ss/vids
    file=~/ss/vids/recording-$(date +%Y%m%d-%H%M%S).mkv
    rec="wf-recorder -c h264_vaapi -d /dev/dri/renderD128 -a@DEFAULT_MONITOR@ -f $file"
    case "$1" in
      region) geom=$(slurp) || exit 0
              $rec -g "$geom" ;;
      monitor) $rec -o "$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')" ;;
      *) echo "usage: screenrec region|monitor|status" >&2; exit 1 ;;
    esac
    exec shotcut "$file"
  '';
in {
  home.packages = with pkgs; [
    grim          # screenshot capture
    slurp         # screenshot region select
    satty         # screenshot preview / annotate
    wf-recorder   # screen recording
    shotcut       # video editor opened after recording
    screenrec     # recording toggle script (above)
    swaybg        # solid-color / image background
    brightnessctl # brightness keys
  ];

  # Stock xdph picker; allow_token_by_default remembers last screen share choice.
  xdg.configFile."hypr/xdph.conf".text = ''
    screencopy {
      allow_token_by_default = true
    }
  '';

  systemd.user.tmpfiles.rules = [ "d %h/ss/pics - - - -" "d %h/ss/vids - - - -" ];

  home.pointerCursor = {
    enable = true;
    package = pkgs.capitaine-cursors;
    name = theme.cursor.name;
    size = theme.cursor.size;
    gtk.enable = true;
    x11.enable = true;
  };

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    extraLuaFiles = {
      main = ../hypr/main.lua;
      workspaces = ../hypr/workspaces.lua;
      binds = ../hypr/binds.lua;
    };
  };
}
