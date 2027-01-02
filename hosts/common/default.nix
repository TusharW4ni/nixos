# Shared base configuration imported by EVERY NixOS host.
# Host-specific hardware, desktop, and network policies live in hosts/<host>/default.nix.
{ config, pkgs, ... }: {
  imports = [
    ../../modules/system/boot.nix
    ../../modules/system/networking.nix
    ../../modules/system/locale.nix
    ../../modules/system/keyd.nix
    ../../modules/system/audio.nix
    ../../modules/system/printing.nix
    ../../modules/system/bluetooth.nix
    ../../modules/system/secrets.nix
    ../../modules/system/docker.nix
    ../../modules/system/syncthing.nix
    ../../modules/system/nix-ld.nix
    ../../modules/system/claude-code.nix
  ];

  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false; # Home Manager runs compinit; twice adds ~0.4 s per shell
  };
  users.users.tushar = {
    isNormalUser = true;
    description = "tushar";
    shell = pkgs.zsh; # configured in home/shell/zsh.nix
    extraGroups = [ "networkmanager" "wheel" "docker" "dialout" ];

    # Decrypted from secrets/tushar-pw.age into /run/agenix/tushar-pw at
    # activation. Contains the output of `mkpasswd -m sha-512`.
    hashedPasswordFile = config.age.secrets.tushar-pw.path;
  };
  
  services.udev.extraRules = ''
    SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", MODE="0666"
  '';

  # Prevent silently-lockable accounts: fail the build if a normal user
  # has no declarative password set.
  users.mutableUsers = false;

  nixpkgs.config.allowUnfree = true;

  # System-wide CLI/core packages available to all users on every host.
  # User-level tools and desktop apps belong in home/packages.nix.
  environment.systemPackages = with pkgs; [
    git
    vim
    wget
    curl
    btop
    tree
    google-chrome
    claude-code
    tailscale
  ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # numtide llm-agents.nix (claude-code) binary cache.
  nix.settings.extra-substituters = [ "https://cache.numtide.com" ];
  nix.settings.extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
}
