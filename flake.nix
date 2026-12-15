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
    # Same idea for Neovim: `ns -u neovim` bumps only neovim-unwrapped (what
    # nixvim wraps). A nixpkgs pin, not upstream neovim's flake, so it stays
    # a cached binary instead of a source build.
    neovim.url = "github:NixOS/nixpkgs/nixos-unstable";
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
      # Neovim 0.13 renamed nvim.desktop to org.neovim.nvim.desktop, but our
      # older nixpkgs' wrapNeovim still does `rm .../nvim.desktop` and fails.
      # Rename it back in a symlink shim (no source rebuild).
      # ponytail: drop the shim once nixpkgs' neovim wrapper.nix stops
      # hardcoding nvim.desktop.
      neovim-unwrapped = let
        u = inputs.neovim.legacyPackages.${prev.stdenv.hostPlatform.system}.neovim-unwrapped;
      in prev.symlinkJoin {
        inherit (u) name version meta;
        paths = [ u ];
        passthru = (u.passthru or { }) // { inherit (u) lua; };
        postBuild = ''
          a=$out/share/applications
          [ -e $a/nvim.desktop ] || mv $a/org.neovim.nvim.desktop $a/nvim.desktop
        '';
      };
      # Discord >= 1.0.171 dropped the legacy module updater nixpkgs relies on,
      # so it dies with "Cannot find module 'discord_desktop_core'". Point its
      # build_info.json at the modules nixpkgs already ships in the store.
      # ponytail: drop this override once nixpkgs packages 1.0.171+ itself.
      # The warning below fires on rebuild once upstream mentions the new
      # module settings (or moves the package), i.e. once it's likely fixed.
      discord = let
        d = (import inputs.nixpkgs-discord {
          system = prev.stdenv.hostPlatform.system;
          config.allowUnfree = true;
        }).discord;
        pkgDir = "${inputs.nixpkgs-discord}/pkgs/by-name/di/discord";
        upstreamFixed = !(builtins.pathExists "${pkgDir}/linux.nix")
          || builtins.any (f: prev.lib.hasInfix "localModulesRoot" (builtins.readFile "${pkgDir}/${f}"))
               [ "linux.nix" "package.nix" ];
      in prev.lib.warnIf upstreamFixed
        "nixpkgs-discord now sets localModulesRoot itself: remove the Discord build_info override in flake.nix"
        (d.override {
        unwrappedDiscord = d.unwrappedDiscord.overrideAttrs (o: {
          postInstall = (o.postInstall or "") + ''
            bi=$out/opt/Discord/resources/build_info.json
            ${prev.jq}/bin/jq --arg m "$out/opt/Discord/modules" \
              '. + {disableUpdater: true, localModulesRoot: $m}' "$bi" > bi.tmp
            mv bi.tmp "$bi"
          '';
        });
      });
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
