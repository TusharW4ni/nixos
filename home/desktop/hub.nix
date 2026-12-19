# Settings hub (Super+A): TUI wrapper (`home/hub/hub.sh`), display layout shim
# (`hyprmon`), Hyprland hub binds (`home/hypr/hub.lua`), and Vicinae shortcuts.
# Idle/lock/nightlight daemons controlled by the hub live in ./power.nix.
{ pkgs, config, ... }:
let
  idle = { lock = 300; off = 330; suspend = 1800; };
  sunset = { start = "20:30"; end = "07:00"; kelvin = 4000; };

  # hyprmon (0.0.17) applies live changes via legacy `hyprctl keyword monitor`,
  # which Lua-config Hyprland rejects. Shim it to `hyprctl eval 'hl.monitor({...})'`.
  hyprctlLua = pkgs.writeShellScriptBin "hyprctl" ''
    real=/run/current-system/sw/bin/hyprctl
    if [ "''${1:-}" = keyword ] && [ "''${2:-}" = monitor ]; then
      IFS=, read -r out mode pos scale flag src <<<"$3"
      if [ "$mode" = disable ]; then
        lua="output = \"$out\", disabled = true"
      else
        lua="output = \"$out\", mode = \"$mode\", position = \"$pos\", scale = $scale"
        [ "$flag" = mirror ] && lua="$lua, mirror = \"$src\""
      fi
      exec "$real" eval "hl.monitor({ $lua })"
    fi
    exec "$real" "$@"
  '';

  # Give hyprmon a writable stub config dir; saved layout lands in ~/.local/state/hyprmon/hyprmon.lua.
  hyprmon = pkgs.writeShellScriptBin "hyprmon" ''
    dir=''${XDG_STATE_HOME:-$HOME/.local/state}/hyprmon
    mkdir -p "$dir"
    export HYPRLAND_CONFIG=$dir/hyprland.lua
    export PATH=${hyprctlLua}/bin:$PATH
    exec ${pkgs.hyprmon}/bin/hyprmon "$@"
  '';

  hub = pkgs.writeShellApplication {
    name = "hub";
    bashOptions = [ "nounset" "pipefail" ]; # no errexit: Esc in a submenu must not close the hub
    runtimeInputs = with pkgs; [
      gum fzf jq gnused coreutils util-linux brightnessctl
      wifitui bluetui wiremix systemd-manager-tui hyprmon pipewire wireplumber
      curl tailscale lazydocker wl-clipboard procps ncurses
      gdu duf smartmontools udisks
    ];
    text = ''
      SYNCTHING_CONFIG=${config.home.homeDirectory}/Sync/.config/syncthing/config.xml
      IDLE_LOCK=${toString idle.lock}
      IDLE_OFF=${toString idle.off}
      IDLE_SUSPEND=${toString idle.suspend}
      SUNSET_START=${sunset.start}
      SUNSET_END=${sunset.end}
      SUNSET_KELVIN=${toString sunset.kelvin}
    '' + builtins.readFile ../hub/lib.sh + builtins.readFile ../hub/hub.sh;
  };

  section = name: title: ''
    #!${pkgs.bash}/bin/bash
    # @vicinae.schemaVersion 1
    # @vicinae.title ${title}
    # @vicinae.mode silent
    # @vicinae.keywords ["hub", "settings", "${name}"]
    ${pkgs.util-linux}/bin/setsid -f ${pkgs.systemd}/bin/systemd-run --user --scope --collect --quiet --slice=app.slice -- ghostty --class=dev.tushar.hub -e hub ${name} >/dev/null 2>&1
  '';
in
{
  home.packages = [ hub hyprmon ] ++ (with pkgs; [ gdu duf smartmontools ]);

  wayland.windowManager.hyprland.extraLuaFiles.hub = ../hypr/hub.lua;

  xdg.configFile."wiremix/wiremix.toml".text = ''
    tab = "output"
    tabs = ["output", "playback", "input"]
    peaks = "off"
    max_volume_percent = 100.0
    enforce_max_volume = true
  '';

  vicinaeScripts = {
    hub-wifi = section "wifi" "Wi-Fi";
    hub-bluetooth = section "bluetooth" "Bluetooth";
    hub-audio = section "audio" "Audio Output and Mixer";
    hub-displays = section "displays" "Displays";
    hub-autolock = section "autolock" "Auto-lock Settings";
    hub-nightlight = section "nightlight" "Night Light";
    hub-power = section "power" "Power Menu";
    hub-keys = section "keys" "Keybinds";
    hub-disk = section "disk" "Disk Space and Health";
    hub-drives = section "drives" "Eject Drive";
  };
}
