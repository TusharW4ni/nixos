# Waybar status bar: layout, modules, helper scripts, and signal wiring.
# Palette, fonts, and RTMIN signal numbers come from lib/theme.nix.
{ pkgs, config, theme, ... }:
let
  c = theme.colors;
  sig = theme.waybarSignals;

  # Lucide maps ASCII too, so only ever use it inside a Pango span.
  ic = cp: "<span font_family='${theme.fonts.icons}'>&#x${cp};</span>";
  icLow = cp: "<span font_family='${theme.fonts.icons}' rise='-1600'>&#x${cp};</span>";
  dim = text: "<span color='${c.muted}'>${text}</span>";

  mic = pkgs.writeShellApplication {
    name = "mic";
    runtimeInputs = with pkgs; [ pipewire wireplumber jq procps gnugrep ];
    text = builtins.readFile ../scripts/mic.sh;
  };

  svc = pkgs.writeShellApplication {
    name = "svc";
    runtimeInputs = with pkgs; [ systemd tailscale docker jq gawk gnugrep gnused curl coreutils ];
    text = ''
      SYNCTHING_CONFIG=${config.home.homeDirectory}/Sync/.config/syncthing/config.xml
    '' + builtins.readFile ../scripts/svc.sh;
  };

  service = name: {
    exec = "svc ${name}";
    return-type = "json";
    interval = 5;
    signal = sig.services;
    on-click = "hub ${name}";
  };
in
{
  home.packages = [ mic svc pkgs.brightnessctl ];

  programs.waybar = {
    enable = true;
    # Waybar 0.15.0 sends legacy "dispatch workspace N" which Hyprland Lua rejects.
    # ponytail: drop once nixpkgs ships waybar > 0.15.0 (Alexays/Waybar#5013).
    package = pkgs.waybar.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../../pkgs/waybar-lua-dispatch.patch ];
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
      "custom/recording" = {
        exec = "screenrec status";
        interval = 1;
        on-click = "screenrec";
      };
      "custom/notif" = {
        exec = "notif status";
        return-type = "json";
        interval = 5;
        signal = sig.notifications;
        on-click = "notif toggle";
        on-click-right = "dnd";
      };
      "hyprland/submap" = { format = "{}"; tooltip = false; };
      "custom/mic" = {
        exec = "mic";
        return-type = "json";
        interval = 1;
        signal = sig.mic;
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
        format-plugged = "${icLow "e37f"}  {capacity}%";
        format-full = "${icLow "e37f"}  {capacity}%";
        format-icons = [ (icLow "e056") (icLow "e057") (icLow "e055") ];
        tooltip-format = "on battery · {timeTo}";
        tooltip-format-charging = "charging to 80% · {timeTo}";
        tooltip-format-plugged = "on wall power, battery idle at the 80% limit";
        tooltip-format-full = "on wall power, battery idle at the 80% limit";
      };
    };

    style = import ./waybar-style.nix { inherit theme; };
  };
}
