# Host: nixos-vivobook — daily driver laptop (Hyprland desktop, Intel Alder Lake iGPU).
# Shared OS modules, user account, and base packages live in ../common/default.nix.
{ pkgs, ... }: {
  imports = [
    ../common
    ./hardware-configuration.nix

    # Laptop hardware & memory tuning
    ../../modules/system/battery.nix
    ../../modules/system/memory.nix
    ../../modules/system/gdrive.nix

    # Transmission daemon for stig (BitTorrent TUI)
    ../../modules/system/transmission.nix

    # Hyprland desktop & peripherals
    ../../modules/desktop/session.nix
    ../../modules/desktop/fonts.nix
    ../../modules/desktop/hyprland.nix
    ../../modules/desktop/steam.nix
    ../../modules/desktop/wivrn.nix
    ../../modules/desktop/displaylink.nix
  ];

  networking.hostName = "nixos-vivobook";

  # SSH reachable over Tailscale only, not on LAN/public Wi-Fi.
  services.openssh = {
    enable = true;
    openFirewall = false;
  };
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 22 ];

  # Passwordless sudo for tushar so Claude Code (running as tushar, no tty)
  # can apply config itself. Any process running as tushar gets root silently.
  security.sudo.extraRules = [{
    users = [ "tushar" ];
    commands = [{ command = "ALL"; options = [ "NOPASSWD" ]; }];
  }];

  # Hard-link identical files in the store (weekly). Saves space without
  # slowing every build the way auto-optimise-store does.
  nix.optimise.automatic = true;

  # Hardware video decode/encode (VA-API) on the Alder Lake iGPU. Without it,
  # Chrome, Slack and Discord decode video calls on the CPU.
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  # Mac-formatted (APFS) drives. Out-of-tree driver; mounts read-only unless
  # given the `readwrite` option, which upstream calls experimental.
  boot.supportedFilesystems.apfs = true;

  system.stateVersion = "26.05";
}
