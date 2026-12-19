# Desktop idle, lock screen, and night light daemons (hypridle, hyprlock, hyprsunset).
# Runtime overrides are written by the settings hub (home/desktop/hub.nix) to ~/.local/state/.
{ pkgs, config, theme, ... }:
let
  c = theme.colors;
  idle = { lock = 300; off = 330; suspend = 1800; };
  sunset = { start = "20:30"; end = "07:00"; kelvin = 4000; };

  dpms = action: ''hyprctl dispatch 'hl.dsp.dpms({ action = "${action}" })' '';

  sunsetDefaults = pkgs.writeTextDir "hypr/hyprsunset.conf" ''
    profile {
        time = ${sunset.end}
        identity = true
    }

    profile {
        time = ${sunset.start}
        temperature = ${toString sunset.kelvin}
    }
  '';
in
{
  services.hypridle = {
    enable = true;
    importantPrefixes = [ "$" "source" ];
    settings = {
      "$lock" = idle.lock;
      "$off" = idle.off;
      "$suspend" = idle.suspend;
      source = "${config.xdg.stateHome}/hypridle/overrides.conf";
      general = {
        lock_cmd = "pidof hyprlock || ${config.programs.hyprlock.package}/bin/hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = dpms "enable";
      };
      listener = [
        { timeout = "$lock"; on-timeout = "loginctl lock-session"; }
        # Screen-off and suspend only when unplugged.
        {
          timeout = "$off";
          on-timeout = "[ \"$(cat /sys/class/power_supply/AC0/online)\" = 1 ] || ${dpms "disable"}";
          on-resume = dpms "enable";
        }
        {
          timeout = "$suspend";
          on-timeout = "[ \"$(cat /sys/class/power_supply/AC0/online)\" = 1 ] || systemctl suspend";
        }
      ];
    };
  };

  # Keeps idle timers inhibited across logins when "auto-lock off" is toggled in hub.
  systemd.user.services.autolock-off = {
    Unit = {
      Description = "Auto-lock disabled (idle inhibitor)";
      ConditionPathExists = "%h/.local/state/hypridle/off";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service.ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=idle --who=hub --why=auto-lock-off ${pkgs.coreutils}/bin/sleep infinity";
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.tmpfiles.rules = [
    "d %h/.local/state/hypridle - - - -"
    "f %h/.local/state/hypridle/overrides.conf - - - -"
  ];

  programs.hyprlock = {
    enable = true;
    # hyprlock has no caret; patch draws a blinking bar after the typed dots.
    package = pkgs.hyprlock.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../../pkgs/hyprlock-caret.patch ];
    });
    settings =
      let
        fg = "rgb(${theme.hex c.fg})";
      in
      {
        general.hide_cursor = true;
        animations.enabled = false;
        background = [{ monitor = ""; color = "rgb(${theme.hex c.bg})"; }];
        label = [{
          monitor = "";
          text = ''cmd[update:1000] date "+<span font_features='tnum'>%a %m/%d · %H:%M:%S</span>"'';
          color = fg;
          font_family = theme.fonts.ui;
          font_size = 11;
          position = "0, -8";
          halign = "center";
          valign = "top";
        }];
        input-field = [{
          monitor = "";
          size = "600, 40";
          outline_thickness = 0;
          inner_color = "rgba(00000000)";
          font_color = fg;
          font_family = theme.fonts.mono;
          dots_text_format = "<b>*</b>";
          dots_size = 0.35;
          dots_rounding = 0;
          dots_spacing = 0.3;
          dots_center = true;
          placeholder_text = "";
          fail_text = ''<span foreground="#${c.crit}">$FAIL</span>'';
          fade_on_empty = false;
          halign = "center";
          valign = "center";
        }];
      };
  };

  systemd.user.services.hyprsunset = {
    Unit = {
      Description = "Night light (hyprsunset)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.writeShellScript "hyprsunset-start" ''
        saved=''${XDG_STATE_HOME:-$HOME/.local/state}/hyprsunset
        if [ -f "$saved/hypr/hyprsunset.conf" ]; then
          export XDG_CONFIG_HOME=$saved
        else
          export XDG_CONFIG_HOME=${sunsetDefaults}
        fi
        exec ${pkgs.hyprsunset}/bin/hyprsunset
      ''}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
