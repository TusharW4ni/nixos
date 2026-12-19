# Flake package overlays: single-input fast-bump pins and upstream workarounds.
#
# Why separate nixpkgs inputs exist:
#   - nixpkgs-claude  -> `ns -u nixpkgs-claude` bumps claude-code alone
#   - nixpkgs-discord -> `ns -u nixpkgs-discord` bumps discord alone (client refuses old versions)
#   - neovim          -> `ns -u neovim` bumps Neovim nightly (libghostty-vt :terminal)
{ inputs }:
final: prev:
let
  system = prev.stdenv.hostPlatform.system;
  importUnfree = input: import input {
    inherit system;
    config.allowUnfree = true;
  };
in
{
  claude-code = (importUnfree inputs.nixpkgs-claude).claude-code;

  # Nightly package already ships the nvim.desktop compat copy that
  # nixpkgs' wrapNeovim expects.
  # ponytail: switch back to a nixpkgs pin once a stable release ships libghostty-vt (neovim#43184).
  neovim-unwrapped = inputs.neovim.packages.${system}.default;

  # Discord >= 1.0.171 dropped the legacy module updater nixpkgs relies on,
  # crashing with "Cannot find module 'discord_desktop_core'". Point its
  # build_info.json at the store-shipped modules instead.
  # ponytail: drop this override once nixpkgs packages 1.0.171+ itself (the
  # warnIf below fires automatically once upstream mentions localModulesRoot).
  discord =
    let
      d = (importUnfree inputs.nixpkgs-discord).discord;
      pkgDir = "${inputs.nixpkgs-discord}/pkgs/by-name/di/discord";
      upstreamFixed =
        !(builtins.pathExists "${pkgDir}/linux.nix")
        || builtins.any
          (f: prev.lib.hasInfix "localModulesRoot" (builtins.readFile "${pkgDir}/${f}"))
          [ "linux.nix" "package.nix" ];
    in
    prev.lib.warnIf upstreamFixed
      "nixpkgs-discord now sets localModulesRoot itself: remove the Discord override in overlays/default.nix"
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
}
