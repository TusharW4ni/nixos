{
  description = "tushar's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Live systemd-job tree on the boot/shutdown console. Module enabled in
    # modules/system/boot.nix.
    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    herdr.url = "github:herdrdev/herdr/v0.9.0";
    # Collie: phone PWA for herdr panes, served over Tailscale. Prebuilt
    # release binary; update with `nix flake update collie` (no self-update).
    collie.url = "github:AltanS/collie";
    # Hex local voice dictation. Upstream flake: builds the Rust binary and
    # ships a home-manager module (systemd user service + settings). Wired up
    # via programs.hex in home/tushar.nix.
    # Second copy of nixos-unstable used only for claude-code (overlay below),
    # so `ns -u nixpkgs-claude` bumps Claude Code without touching the rest
    # of the system.
    nixpkgs-claude.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Same idea for Discord: its client refuses to start once outdated, so
    # `ns -u nixpkgs-discord` bumps it alone.
    nixpkgs-discord.url = "github:NixOS/nixpkgs/nixos-unstable";
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs = inputs@{ self, nixpkgs, home-manager, ... }:
  let
    claudeOverlay = final: prev: {
      claude-code = (import inputs.nixpkgs-claude {
        system = prev.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      }).claude-code;
      discord = (import inputs.nixpkgs-discord {
        system = prev.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      }).discord;
    };
  in {
    nixosConfigurations.nixos-vivobook = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./hosts/nixos-vivobook/default.nix
        inputs.agenix.nixosModules.default
        { nixpkgs.overlays = [ claudeOverlay ]; }
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "hm-bak";
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.tushar.imports = [ ./home/tushar.nix ./home/vivobook.nix ];
        }
      ];
    };

    nixosConfigurations.latitude7490 = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./hosts/latitude7490/default.nix
        inputs.agenix.nixosModules.default
        { nixpkgs.overlays = [ claudeOverlay ]; }
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "hm-bak";
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.tushar.imports = [ ./home/tushar.nix ./home/latitude.nix ];
        }
      ];
    };
  };
}
