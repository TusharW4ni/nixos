# Vivobook-only Home Manager profile: full Hyprland desktop stack.
{ ... }: {
  imports = [
    ../desktop/hyprland.nix
    ../desktop/terminal.nix
    ../desktop/terminal-browser.nix
    ../desktop/waybar.nix
    ../desktop/notifications.nix
    ../desktop/vicinae.nix
    ../desktop/switchblade.nix
    ../desktop/hub.nix
    ../desktop/power.nix
    ../desktop/yazi.nix
    ../desktop/obs.nix
    ../desktop/sioyek.nix
    ../desktop/rclone.nix
    ../desktop/standup.nix
  ];

  # Polkit password prompts under Hyprland.
  services.hyprpolkitagent.enable = true;

  # wayvr (desktop-in-VR via WiVRn) segfaults on wlr-screencopy shm frames (26.8.0);
  # PipeWire routes through xdph and passes GPU dmabufs instead.
  xdg.configFile."wayvr/conf.d/capture.yaml".text = ''
    capture_method: pipewire
  '';
}
