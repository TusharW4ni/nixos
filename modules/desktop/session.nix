{ config, pkgs, ... }: {
  # Session plumbing for the Hyprland-only desktop. Replaces plasma.nix on the
  # vivobook and re-adds what Plasma used to turn on implicitly.

  # Login: at boot greetd autologins straight into Hyprland, which runs hyprlock
  # first (HYPR_AUTOLOGIN, see home/hypr/main.lua). A text greeter can't draw on
  # the DisplayLink dock monitor (evdi has no console), so the lid had to be
  # opened to log in. After logout, tuigreet on tty1 is the fallback.
  services.greetd = {
    enable = true;
    useTextGreeter = true; # keep boot messages from drawing over the greeter
    settings.initial_session = {
      user = "tushar";
      command = "${pkgs.coreutils}/bin/env HYPR_AUTOLOGIN=1 ${config.programs.hyprland.package}/bin/start-hyprland";
    };
    settings.default_session.command = builtins.concatStringsSep " " [
      "${pkgs.tuigreet}/bin/tuigreet --time --remember --asterisks"
      "--cmd ${config.programs.hyprland.package}/bin/start-hyprland"
      "--theme 'border=darkgray;text=white;prompt=white;time=darkgray;action=darkgray;button=white;container=black;input=white'"
    ];
  };

  # Secret store (replaces kwallet). PAM unlocks it at login, since greetd's
  # stack includes `login`.
  services.gnome.gnome-keyring.enable = true;
  # Setting this overrides Hyprland's own portal config, so keep `default`.
  xdg.portal.config.hyprland = {
    default = [ "hyprland" "gtk" ];
    "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
  };

  # PAM service for the lock screen; without it hyprlock can't unlock.
  programs.hyprlock.enable = true;
  # Autologin skips the login password, so hyprlock's unlock opens the keyring.
  security.pam.services.hyprlock.enableGnomeKeyring = true;

  # Services Plasma turned on implicitly.
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  services.udisks2.enable = true;
  services.fwupd.enable = true;
  programs.fuse.enable = true; # fusermount wrappers (rclone mounts)

  # Power key and lid. A short power-key press goes to Hyprland (power menu);
  # holding it still powers off. Lid: suspend when undocked, ignore when an
  # external monitor is connected (Hyprland turns eDP-1 off instead).
  services.logind.settings.Login = {
    HandlePowerKey = "ignore";
    HandlePowerKeyLongPress = "poweroff";
    HandleLidSwitch = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
}
