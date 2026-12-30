# Switchblade (Alt+Space): native launcher by Anomaly, next to Vicinae (Super+Space).
# Not in nixpkgs, so this repackages the release DEB. To bump: change version and
# take the .deb digest from https://github.com/anomalyco/switchblade/releases.
{ pkgs, lib, theme, ... }:
let
  c = theme.colors;

  switchblade = pkgs.stdenv.mkDerivation rec {
    pname = "switchblade";
    version = "0.1.22";
    src = pkgs.fetchurl {
      url = "https://github.com/anomalyco/switchblade/releases/download/v${version}/switchblade-${version}-linux-x64.deb";
      sha256 = "1b12e3ffed8773e84bc3f7b2b9b38fa7488698840530c147a7c85bdc86bc772b";
    };
    nativeBuildInputs = with pkgs; [ dpkg autoPatchelfHook makeWrapper ];
    buildInputs = with pkgs; [
      stdenv.cc.cc.lib cairo libpng harfbuzz fontconfig freetype
      wayland libxkbcommon libxcb
    ];
    # Loaded with dlopen, so autoPatchelf cannot see them.
    runtimeDependencies = with pkgs; [
      vulkan-loader libGL dbus glib gdk-pixbuf librsvg sqlite wayland libxkbcommon
    ];
    installPhase = ''
      cp -r usr $out
      wrapProgram $out/bin/switchblade --suffix PATH : ${lib.makeBinPath (with pkgs; [
        curl wl-clipboard wtype xdg-utils libnotify # wtype: paste into apps
      ])}
    '';
  };
in
{
  home.packages = [ switchblade ];

  # Everything else (pins, aliases, hotkeys) lives in overrides.tsv, which the
  # app rewrites itself.
  xdg.configFile."switchblade/theme.toml".text = ''
    appearance = "dark"
    surface = "${c.bg}ff"
    surface_elevated = "${c.bgDim}"
    text = "${c.fg}"
    text_muted = "${c.fgMuted}"
    accent = "${c.fg}"
    accent_text = "${c.bg}"
    selection = "${c.bgSelection}"
    border = "${c.border}"
  '';

  systemd.user.services.switchblade = {
    Unit = {
      Description = "Switchblade launcher";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      # Reapplied on every start, so these two win over the Settings UI.
      ExecStartPre = [
        # The store is read-only; bump the version above instead.
        "${switchblade}/bin/switchblade ctl config set auto_updates false"
        # Keep file search out of the Drive mount. Matches by name, not path.
        "${switchblade}/bin/switchblade ctl config set search.file_ignore_patterns gdrive"
      ];
      ExecStart = "${switchblade}/bin/switchblade --background";
      Restart = "on-failure";
      KillMode = "process"; # apps launched from it survive a restart
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
