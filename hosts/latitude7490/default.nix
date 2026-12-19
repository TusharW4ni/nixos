# Host: latitude7490 — headless quasi-server laptop reachable over Tailscale.
# Shared OS modules, user account, and base packages live in ../common/default.nix.
{ ... }: {
  imports = [
    ../common
    ./hardware-configuration.nix
  ];

  networking.hostName = "latitude7490";

  # Remote access over Tailscale / LAN for headless operation.
  services.openssh.enable = true;

  # Default systemd behavior suspends on lid close even when plugged in.
  # Keep awake on AC so it stays reachable over Tailscale; still suspend on battery.
  services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";

  system.stateVersion = "25.05";
}
