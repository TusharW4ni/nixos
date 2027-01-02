# System-wide Claude Code hooks. Claude merges these with ~/.claude/settings.json,
# which stays hand-edited.
{ pkgs, ... }:
let
  # Lets herdr reopen Claude panes in the same conversation after a reboot.
  hook = {
    type = "command";
    command = "${pkgs.python3}/bin/python3 -I ${../../home/scripts/claude-herdr-resume.py}";
    timeout = 10;
  };
in
{
  environment.etc."claude-code/managed-settings.json".text = builtins.toJSON {
    hooks = {
      SessionStart = [ { hooks = [ hook ]; } ];
      UserPromptSubmit = [ { hooks = [ hook ]; } ];
    };
  };
}
