# terminal-browser: Chromium drawn inside Ghostty via the kitty graphics protocol.
# Upstream ships prebuilt Electron binaries; they run through nix-ld
# (modules/system/nix-ld.nix), so nothing is patched for NixOS here.
# To bump: take version + linux-x64 sha256 from https://terminal-browser.sh/install
# (`terminal-browser upgrade` cannot write to the store).
{ pkgs, ... }:
let
  terminal-browser = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "terminal-browser";
    version = "0.19.0";
    src = pkgs.fetchurl {
      url = "https://terminal-browser.sh/install/dl/stable/v${version}/terminal-browser-linux-x64.tar.gz";
      sha256 = "9244661b7905c52df1d54a7b1e8647b316ac81e3173c8b2971b6579772d1da7b";
    };
    dontFixup = true; # prebuilt binaries; keep them byte-identical

    # The profile directory (cookies, logins) is named after a hash of the
    # install path. Pin it, or every version bump would start logged out.
    installPhase = ''
      mkdir -p $out/bin
      cp -r . $out/app
      substituteInPlace $out/app/{cli,browser}/dist/main.js \
        --replace-fail 'update(stableIdentity(INSTALL_ROOT.root))' 'update("nix")'
      ln -s $out/app/bin/terminal-browser $out/bin/terminal-browser
    '';
  };
in
{
  home.packages = [ terminal-browser ];

  xdg.configFile."terminal-browser/settings.json".text = builtins.toJSON {
    "telemetry.usage" = "off";
    "telemetry.crashReports" = "off";
    "updates.check" = "off";
  };

  # Marks first-run setup as done. Otherwise it links agent skills into
  # ~/.claude, ~/.agents and ~/.gemini and edits VS Code-style editor settings.
  home.file.".local/state/terminal-browser/setup-version".text =
    "v${terminal-browser.version} ${terminal-browser}/app\n";
}
