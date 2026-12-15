{ lib, stdenv, fetchurl, autoPatchelfHook }:

# OpenCode V2 from the release tarball; nixpkgs still ships 1.x, which rejects
# the V2 `permissions` ruleset in project opencode.json files.
# ponytail: drop this and use pkgs.opencode once nixpkgs reaches 2.x.
# Bump: version + the opencode-linux-x64.tar.gz line of the release's SHA256SUMS.
stdenv.mkDerivation rec {
  pname = "opencode";
  version = "2.5.1";

  src = fetchurl {
    url = "https://github.com/sst/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
    sha256 = "44fb9fb3de611c98ea42a1f5b5fc016952044f69afafd392b86f867b64291def";
  };
  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # Bun appends the app bundle to the executable; stripping cuts it off.
  dontStrip = true;

  installPhase = ''
    install -Dm755 opencode $out/bin/opencode
  '';

  meta = {
    description = "AI coding agent for the terminal";
    homepage = "https://opencode.ai";
    license = lib.licenses.mit;
    mainProgram = "opencode";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
