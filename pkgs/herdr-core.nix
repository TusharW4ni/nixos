{ lib, stdenvNoCC, fetchurl }:

# herdr-core: the agent/terminal runtime behind the Herdr desktop app (separate
# from the herdr TUI, which has its own server). Upstream ships a static binary;
# source build needs vendored submodules, so we take the release tarball.
# Bump: version + sha256 from https://releases.herdr.dev/core/latest.json.
# `hc update` can't replace the store copy; update here instead.
stdenvNoCC.mkDerivation rec {
  pname = "herdr-core";
  version = "0.1.23";

  src = fetchurl {
    url = "https://releases.herdr.dev/core/${version}/herdr-core-linux-x86_64.tar.gz";
    sha256 = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d";
  };
  sourceRoot = ".";

  installPhase = ''
    install -Dm755 herdr-core $out/bin/herdr-core
    ln -s herdr-core $out/bin/hc
  '';

  meta = {
    description = "Runtime that keeps Herdr agent terminals alive";
    homepage = "https://herdr.dev/core/";
    license = lib.licenses.asl20;
    mainProgram = "herdr-core";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
