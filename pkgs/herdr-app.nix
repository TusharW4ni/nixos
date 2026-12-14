{ lib, stdenv, fetchurl, autoPatchelfHook, makeWrapper, makeDesktopItem, copyDesktopItems
, libgcc, libxcb, libxkbcommon, libGL, vulkan-loader, wayland, herdr-core }:

# Herdr desktop app: native window over herdr-core (which runs the terminals).
# Release tarball, patched for NixOS. EGL/Vulkan/Wayland are dlopen'd, hence
# runtimeDependencies. herdr-core is put on PATH so the app never tries to
# install its own into ~/.local/bin.
# Bump: version + sha256 from https://releases.herdr.dev/app/latest.json.
stdenv.mkDerivation rec {
  pname = "herdr-app";
  version = "0.1.21";

  src = fetchurl {
    url = "https://releases.herdr.dev/app/${version}/herdr-app-linux-x86_64.tar.gz";
    sha256 = "bcd5055b2309268cdd9e7fa4b6ddfa3e3abc5c6ffb133dcbe61cea44a4a51d35";
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper copyDesktopItems ];
  buildInputs = [ libgcc libxcb libxkbcommon ];
  runtimeDependencies = [ libGL vulkan-loader wayland libxkbcommon ];

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-app $out/libexec/herdr-app
    install -Dm644 herdr-app.svg $out/share/icons/hicolor/scalable/apps/herdr-app.svg
    makeWrapper $out/libexec/herdr-app $out/bin/herdr-app \
      --prefix PATH : ${lib.makeBinPath [ herdr-core ]}
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "herdr-app";
      desktopName = "Herdr";
      exec = "herdr-app";
      icon = "herdr-app";
      categories = [ "Development" ];
    })
  ];

  meta = {
    description = "Desktop app for running coding agents on herdr-core";
    homepage = "https://herdr.dev/";
    license = lib.licenses.asl20;
    mainProgram = "herdr-app";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
