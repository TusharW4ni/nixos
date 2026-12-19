# Custom user CLI scripts installed on PATH.
# Convention: add a standalone script in `home/scripts/<name>.sh` and register
# it here via `pkgs.writeShellApplication` (with explicit `runtimeInputs`).
{ pkgs, ... }:
let
  nixos-switch = pkgs.writeShellApplication {
    name = "nixos-switch";
    runtimeInputs = with pkgs; [ curl jq gnused git nix-output-monitor coreutils gawk nettools ];
    text = builtins.readFile ./scripts/nixos-switch.sh;
  };

  # `devices [url]` opens iPhone + iPad (WebKit) + desktop Chrome against one dev server.
  # Each device keeps its own login state in ~/.local/state/devices.
  devices = pkgs.writeShellScriptBin "devices" ''
    URL="''${1:-http://localhost:3000}"
    STATE="$HOME/.local/state/devices"
    mkdir -p "$STATE"
    open_device() {
      local name="$1" file="$STATE/$2.json"
      [ -s "$file" ] || echo '{"cookies":[],"origins":[]}' > "$file"
      ${pkgs.playwright-test}/bin/playwright open -b webkit --device="$name" \
        --load-storage="$file" --save-storage="$file" "$URL" &
    }
    open_device "iPhone 15 Pro" iphone
    open_device "iPad Pro 11" ipad
    google-chrome-stable --new-window "$URL" >/dev/null 2>&1 &
    wait
  '';

  # `scan [path/name]` scans one page from the Epson WF-2530 (modules/system/printing.nix) to PNG.
  scan = pkgs.writeShellScriptBin "scan" ''
    set -e
    out="''${1:-scan-$(date +%Y%m%d-%H%M%S)}"
    case "$out" in *.png) ;; *) out="$out.png" ;; esac
    mkdir -p "$(dirname "$out")"
    scanimage -d epson2:net:192.168.1.73 --mode Color --resolution 300 \
      --format=png -o "$out"
    echo "$out"
  '';

  # Run every Claude Code session inside claude.slice (home/programs.nix) for CPU/OOM isolation.
  # Shadows /run/current-system/sw/bin/claude on PATH.
  claude = pkgs.writeShellScriptBin "claude" ''
    real=/run/current-system/sw/bin/claude
    [ -S "''${XDG_RUNTIME_DIR:-/nonexistent}/bus" ] || exec "$real" "$@"
    exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet --collect --slice=claude.slice -- "$real" "$@"
  '';
in
{
  home.packages = [
    nixos-switch
    devices
    scan
    claude
  ];
}
