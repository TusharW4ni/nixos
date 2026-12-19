{
  description = "tushar's NixOS configuration (nixos-vivobook & latitude7490)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Live systemd-job tree on the boot/shutdown console (modules/system/boot.nix).
    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Hex local voice dictation (home/programs.nix -> programs.hex).
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    herdr.url = "github:herdrdev/herdr/v0.9.0";
    # Collie: phone PWA for herdr panes over Tailscale (`ns -u collie` to bump).
    collie.url = "github:AltanS/collie";

    # Single-package fast-bump inputs (wired in overlays/default.nix):
    #   `ns -u nixpkgs-claude`  -> bumps claude-code alone
    #   `ns -u nixpkgs-discord` -> bumps discord alone (refuses to start if old)
    #   `ns -u neovim`          -> bumps Neovim nightly (libghostty-vt :terminal)
    nixpkgs-claude.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-discord.url = "github:NixOS/nixpkgs/nixos-unstable";
    neovim.url = "github:nix-community/neovim-nightly-overlay";
  };

  outputs = inputs@{ self, nixpkgs, home-manager, ... }:
  let
    theme = import ./lib/theme.nix;
    overlay = import ./overlays { inherit inputs; };

    mkHost = { host, homeModules ? [ ], system ? "x86_64-linux" }:
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs theme; };
        modules = [
          ./hosts/${host}/default.nix
          inputs.agenix.nixosModules.default
          { nixpkgs.overlays = [ overlay ]; }
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-bak";
            home-manager.extraSpecialArgs = { inherit inputs theme; };
            home-manager.users.tushar.imports = [ ./home/tushar.nix ] ++ homeModules;
          }
        ];
      };
  in {
    nixosConfigurations = {
      nixos-vivobook = mkHost {
        host = "nixos-vivobook";
        homeModules = [ ./home/hosts/vivobook.nix ];
      };
      latitude7490 = mkHost {
        host = "latitude7490";
        homeModules = [ ./home/hosts/latitude.nix ];
      };
    };
  };
}
