{ lib, stdenv, fetchurl, autoPatchelfHook }:

# OpenCode V2 from the release tarball; nixpkgs still ships 1.x, which rejects
# the V2 `permissions` ruleset in project opencode.json files.
# ponytail: drop this and use pkgs.opencode once nixpkgs reaches 2.x.
# Bump: `ns -u opencode` (version + tarball sha256 from the latest GitHub release).
stdenv.mkDerivation rec {
  pname = "opencode";
  version = "2.6.6";

  src = fetchurl {
    url = "https://github.com/sst/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
    sha256 = "66c939505a2f03124afbe472501be419ab12c41458563ae09932c8bc6aa5072e";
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
