# Waybar CSS generated from lib/theme.nix palette and fonts.
{ theme }:
let
  c = theme.colors;
in
''
  * {
    font-family: "${theme.fonts.ui}";
    font-size: 15px;
    font-feature-settings: "tnum";
    border: none;
    border-radius: 0;
    min-height: 0;
    box-shadow: none;
  }
  window#waybar {
    background: ${c.bg};
    color: ${c.fg};
  }
  tooltip {
    background: ${c.bg};
    border: 1px solid ${c.borderSubtle};
  }
  tooltip label {
    color: ${c.fg};
  }
  #workspaces button {
    padding: 0 7px;
    color: ${c.muted};
    background: transparent;
  }
  #workspaces button:hover {
    background: ${c.bgDim};
    color: ${c.fg};
  }
  #workspaces button.active {
    color: ${c.fgBright};
  }
  #workspaces button.urgent {
    color: ${c.crit};
  }
  #custom-recording,
  #custom-mic.live,
  #custom-tailscale.down, #custom-syncthing.down,
  #custom-docker.down, #custom-gdrive.down,
  #battery.critical:not(.charging) {
    color: ${c.crit};
  }
  #custom-notif.dnd,
  #submap,
  #custom-syncthing.syncing,
  #battery.warning:not(.charging) {
    color: ${c.warn};
  }
  #custom-notif.empty,
  #custom-mic.idle,
  #custom-mic.muted,
  #custom-tailscale.up, #custom-syncthing.up,
  #custom-docker.up, #custom-gdrive.up,
  #pulseaudio.muted,
  #network.disconnected {
    color: ${c.muted};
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
''
