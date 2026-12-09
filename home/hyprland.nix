# Home Manager config for the Hyprland session: keybinds, bar, launcher,
# notifications, and the small Wayland tool belt it needs. Imported from
# home/tushar.nix. The system-level enable lives in modules/desktop/hyprland.nix.
{ pkgs, ... }:
let
  # Toggle screen recording. `screenrec region|monitor` starts one; calling it
  # again while wf-recorder runs stops it, and the first call then opens the
  # file in Shotcut. `screenrec status` prints the waybar label (empty = idle).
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
    # .mkv stays playable if wf-recorder dies mid-recording (.mp4 is lost).
    # Intel iGPU encode (VAAPI), audio = monitor of the default output sink.
    file=~/ss/vids/recording-$(date +%Y%m%d-%H%M%S).mkv
    rec="wf-recorder -c h264_vaapi -d /dev/dri/renderD128 -a@DEFAULT_MONITOR@ -f $file"
    case "$1" in
      region) geom=$(slurp) || exit 0 # Esc cancels
              $rec -g "$geom" ;;
      monitor) $rec -o "$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')" ;;
      *) echo "usage: screenrec region|monitor|status" >&2; exit 1 ;;
    esac
    exec shotcut "$file"
  '';
in {
  # Wayland tools used by the session / keybinds below. ghostty and
  # wl-clipboard are already in home/tushar.nix, so they're not repeated here.
  home.packages = with pkgs; [
    grim          # screenshot capture
    slurp         # screenshot region select
    satty         # screenshot preview / annotate
    wf-recorder   # screen recording
    shotcut       # video editor opened after a recording (crop, trim, text)
    screenrec     # recording toggle script (above)
    swaybg        # solid-color / image background
    brightnessctl # brightness keys
  ];

  # Stock xdph picker (hyprland-share-picker). The thumbnail picker
  # (hyprland-preview-share-picker) often showed an empty screen list on the
  # DisplayLink monitor, where screencopy falls back from DMA-BUF to SHM.
  # allow_token_by_default lets apps remember the last choice instead of
  # prompting every time. Needs `systemctl --user restart
  # xdg-desktop-portal-hyprland` to pick up changes.
  xdg.configFile."hypr/xdph.conf".text = ''
    screencopy {
      allow_token_by_default = true
    }
  '';

  # Screenshots save to ~/ss/pics, recordings to ~/ss/vids. Create both up front so satty can save.
  systemd.user.tmpfiles.rules = [ "d %h/ss/pics - - - -" "d %h/ss/vids - - - -" ];

  # Cursor: Capitaine (white), an XCursor theme. GTK/X11 apps read these
  # settings; Hyprland itself gets XCURSOR_* from hypr/main.lua.
  home.pointerCursor = {
    enable = true;
    package = pkgs.capitaine-cursors;
    name = "capitaine-cursors-white";
    size = 24;
    gtk.enable = true;
    x11.enable = true;
  };

  # Hyprland window manager config, written in Lua (hyprlang is deprecated
  # and removed in 0.57). The config itself lives in ./hypr/main.lua.
  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    extraLuaFiles.main = ./hypr/main.lua;
  };
}
