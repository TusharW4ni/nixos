# Status bar: pure black, Atkinson Hyperlegible Next, thin Lucide line icons.
# Approved look: docs/superpowers/specs/2026-10-19-hyprland-polish-research/bar-mockup.html (variant C).
# Signals: 8 = notifications (the pane refreshes it), 9 = mic, 10 = service icons.
{ pkgs, config, ... }:
let
  # Lucide maps letters and digits to icons too, so it's only ever used
  # inside a span, never in the font-family list. Codepoints: lucide 0.563.0.
  ic = cp: "<span font_family='lucide'>&#x${cp};</span>";
  # Glyphs next to text (battery, wifi, volume, brightness, the notification
  # bell in scripts/notif.sh) sit visibly above it;
  # nudge them down (rise is in Pango units, 1024 = 1pt).
  icLow = cp: "<span font_family='lucide' rise='-1600'>&#x${cp};</span>";
  dim = text: "<span color='#5c5c5c'>${text}</span>";

  mic = pkgs.writeShellApplication {
    name = "mic";
    runtimeInputs = with pkgs; [ pipewire wireplumber jq procps gnugrep ];
    text = builtins.readFile ./scripts/mic.sh;
  };

  svc = pkgs.writeShellApplication {
    name = "svc";
    runtimeInputs = with pkgs; [ systemd tailscale docker jq gawk gnugrep gnused curl coreutils ];
    text = ''
      SYNCTHING_CONFIG=${config.home.homeDirectory}/Sync/.config/syncthing/config.xml # dataDir in modules/system/syncthing.nix
    '' + builtins.readFile ./scripts/svc.sh;
  };
  # One icon per background service: dim while up, red while down, amber
  # while syncthing is syncing. Click opens its hub section; the hub
  # refreshes them with signal 10.
  service = name: {
    exec = "svc ${name}";
    return-type = "json";
    interval = 5;
    signal = 10;
    on-click = "hub ${name}";
  };
in
{
  home.packages = [ mic svc pkgs.brightnessctl ];

  programs.waybar = {
    enable = true;
    # Waybar 0.15.0 sends old-style "dispatch workspace N", which Hyprland's
    # Lua config rejects, so clicking a workspace does nothing. Upstream fix:
    # Alexays/Waybar#5013 (merged after 0.15.0), minus its scroll and test
    # hunks that do not apply to 0.15.0. Drop once waybar > 0.15.0.
    package = pkgs.waybar.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../pkgs/waybar-lua-dispatch.patch ];
    });
    systemd.enable = true;
    settings.mainBar = {
      layer = "top";
      position = "top";
      height = 34;
      modules-left = [ "hyprland/workspaces" ];
      modules-center = [ "custom/clock" "hyprland/submap" ];
      modules-right = [
        "custom/tailscale"
        "custom/syncthing"
        "custom/docker"
        "custom/gdrive"
        "custom/recording"
        "custom/notif"
        "custom/mic"
        "backlight"
        "pulseaudio"
        "bluetooth"
        "network"
        "battery"
      ];

      # e.g. "Fri 10/16 · 14:32:07"
      "custom/clock" = {
        exec = "date '+%a %m/%d · %H:%M:%S'";
        interval = 1;
        tooltip = false;
        on-click = "hub calendar";
      };
      "custom/tailscale" = service "tailscale";
      "custom/syncthing" = service "syncthing";
      "custom/docker" = service "docker";
      "custom/gdrive" = service "gdrive";
      # "● REC 0:42" while recording, hidden otherwise. Click to stop.
      "custom/recording" = {
        exec = "screenrec status";
        interval = 1;
        on-click = "screenrec";
      };
      # Bell + how many notifications are in the pane (dim bell when none),
      # amber bell-off while DND is on. Click opens the pane, right click
      # toggles DND.
      "custom/notif" = {
        exec = "notif status";
        return-type = "json";
        interval = 5; # fallback; the pane signals on every change
        signal = 8;
        on-click = "notif toggle";
        on-click-right = "dnd";
      };
      # Window / workspace mode (double-tap Super / Super+E), hidden otherwise.
      "hyprland/submap" = {
        format = "{}";
        tooltip = false;
      };
      # Always visible: dim when idle, red while an app is capturing, mic-off when muted.
      "custom/mic" = {
        exec = "mic";
        return-type = "json";
        interval = 1;
        signal = 9;
        on-click = "mic toggle";
      };
      backlight = {
        device = "intel_backlight";
        format = "${icLow "e178"}  ${dim "{percent}%"}";
        tooltip = false;
        on-click = "hub brightness";
        on-scroll-up = "brightnessctl -q set 5%+";
        on-scroll-down = "brightnessctl -q set 5%-";
      };
      pulseaudio = {
        format = "${icLow "e1ab"}  ${dim "{volume}%"}";
        format-muted = icLow "e1ac";
        tooltip-format = "{desc}";
        on-click = "hub audio";
      };
      # Shown only while a device is connected.
      bluetooth = {
        format = "";
        format-disabled = "";
        format-off = "";
        format-connected = ic "e1b8";
        tooltip-format-connected = "{device_alias}";
        on-click = "hub bluetooth";
      };
      network = {
        format-wifi = "${icLow "e1ae"}  {essid}";
        format-ethernet = ic "e620";
        format-disconnected = ic "e1af";
        tooltip-format-wifi = "{essid} ({signalStrength}%)";
        tooltip-format-ethernet = "{ifname}";
        tooltip-format-disconnected = "offline";
        on-click = "hub wifi";
      };
      battery = {
        states = { warning = 20; critical = 10; };
        format = "{icon}  {capacity}%";
        format-charging = "${icLow "e054"}  {capacity}%";
        # Plug: on wall power but not charging, i.e. at the charge limit
        # (modules/system/battery.nix). The battery sits idle until unplugged.
        format-plugged = "${icLow "e37f"}  {capacity}%";
        format-full = "${icLow "e37f"}  {capacity}%";
        format-icons = [ (icLow "e056") (icLow "e057") (icLow "e055") ]; # low, medium, full
        tooltip-format = "on battery · {timeTo}";
        tooltip-format-charging = "charging to 80% · {timeTo}";
        tooltip-format-plugged = "on wall power, battery idle at the 80% limit";
        tooltip-format-full = "on wall power, battery idle at the 80% limit";
      };
    };

    style = ''
      * {
        font-family: "Atkinson Hyperlegible Next";
        font-size: 15px;
        font-feature-settings: "tnum";
        border: none;
        border-radius: 0;
        min-height: 0;
        box-shadow: none;
      }
      window#waybar {
        background: #000000;
        color: #e6e6e6;
      }
      tooltip {
        background: #000000;
        border: 1px solid #333333;
      }
      tooltip label {
        color: #e6e6e6;
      }
      #workspaces button {
        padding: 0 7px;
        color: #5c5c5c;
        background: transparent;
      }
      #workspaces button:hover {
        background: #121212;
        color: #e6e6e6;
      }
      #workspaces button.active {
        color: #ffffff;
      }
      #workspaces button.urgent {
        color: #ff8080;
      }
      #custom-recording,
      #custom-mic.live,
      #custom-tailscale.down, #custom-syncthing.down,
      #custom-docker.down, #custom-gdrive.down,
      #battery.critical:not(.charging) {
        color: #ff8080;
      }
      #custom-notif.dnd,
      #submap,
      #custom-syncthing.syncing,
      #battery.warning:not(.charging) {
        color: #f5a524;
      }
      #custom-notif.empty,
      #custom-mic.idle,
      #custom-mic.muted,
      #custom-tailscale.up, #custom-syncthing.up,
      #custom-docker.up, #custom-gdrive.up,
      #pulseaudio.muted,
      #network.disconnected {
        color: #5c5c5c;
      }
      #custom-tailscale, #custom-syncthing, #custom-docker, #custom-gdrive,
      #custom-recording, #custom-notif, #custom-mic, #backlight,
      #pulseaudio, #bluetooth, #network, #battery {
        padding: 0 9px;
      }
      #submap {
        padding-left: 14px;
      }
      #workspaces {
        padding-left: 6px;
      }
      #battery {
        padding-right: 14px;
      }
    '';
  };
}
