# Daily standup draft, sent to me as a Slack DM: `standup` CLI, weekday timer, and the unit the
# settings hub (Super+A > standup) starts. Personal values: ~/.config/standup/config.json.
{ pkgs, ... }:
let
  standup = pkgs.writeShellApplication {
    name = "standup";
    runtimeInputs = with pkgs; [ python3 gh ];
    text = ''exec python3 ${../standup/standup.py} "$@"'';
  };
  notify = pkgs.writeShellScript "standup-notify" ''
    if [ "$SERVICE_RESULT" = success ]; then
      ${pkgs.libnotify}/bin/notify-send -a Standup "Standup ready" "It is in your Slack DM with yourself."
    else
      ${pkgs.libnotify}/bin/notify-send -a Standup -u critical "Standup failed" "journalctl --user -u standup"
    fi
  '';
in
{
  home.packages = [ standup ];

  systemd.user.services.standup = {
    Unit.Description = "Draft the daily standup and send it as a Slack DM";
    Service = {
      Type = "oneshot";
      ExecStart = "${standup}/bin/standup";
      ExecStopPost = "-${notify}";
      Slice = "claude.slice";
      TimeoutStartSec = "30min";
    };
  };

  systemd.user.timers.standup = {
    Unit.Description = "Weekday standup draft at 10:00";
    Timer = {
      OnCalendar = "Mon..Fri 10:00";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
