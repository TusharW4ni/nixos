# Host-aware NixOS switch & update helper (aliased to `ns`).
# Usage:
#   nixos-switch                        # rebuild + switch current host, auto-commit & push
#   nixos-switch --dry                  # dry-activate (preview service restarts, no commit)
#   nixos-switch --diff                 # build + show store package diff vs /run/current-system
#   nixos-switch --host latitude7490    # target a specific flake host
#   nixos-switch --no-commit            # switch without git commit/push
#   nixos-switch -u [input...]          # bump named flake inputs (or all; `herdr`/`opencode` bump release tarballs)
#   nixos-switch -- <extra args>        # pass remaining flags to nixos-rebuild
set -eo pipefail

CONFIG_DIR="$HOME/nixos-config"
HOST="$(hostname)"
ACTION="switch"
AUTO_COMMIT=1
UPDATE=0
UPDATE_INPUTS=()
EXTRA_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      cat <<'EOF'
Usage: nixos-switch [options] [-- <nixos-rebuild args>]

  (no args)              Rebuild + switch current host, auto-commit & push
  --dry, --dry-activate  Preview service restarts without switching or committing
  --diff                 Build + show store package diff vs /run/current-system
  --host <name>          Target a specific flake host (default: current hostname)
  --no-commit            Switch without git commit/push
  -u, --update [in...]   Bump named flake inputs (or all; `herdr`/`opencode` bump release tarballs)
  -h, --help             Show this help
EOF
      exit 0
      ;;
    --host)
      HOST="$2"; shift 2 ;;
    --dry|--dry-activate)
      ACTION="dry-activate"; AUTO_COMMIT=0; shift ;;
    --diff)
      ACTION="diff"; AUTO_COMMIT=0; shift ;;
    --no-commit)
      AUTO_COMMIT=0; shift ;;
    -u|--update)
      UPDATE=1; shift
      while [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; do
        UPDATE_INPUTS+=("$1"); shift
      done
      ;;
    --)
      shift; EXTRA_ARGS+=("$@"); break ;;
    *)
      EXTRA_ARGS+=("$1"); shift ;;
  esac
done

cd "$CONFIG_DIR"

# `herdr` desktop app + core are release tarballs in pkgs/herdr-{app,core}.nix, not flake inputs.
bump_herdr() {
  local k f v h
  for k in core app; do
    f="pkgs/herdr-$k.nix"
    read -r v h < <(curl -fsSL "https://releases.herdr.dev/$k/latest.json" \
      | jq -r '[.version, .targets["linux-x86_64"].sha256] | @tsv')
    [[ $v =~ ^[0-9]+(\.[0-9]+)*$ && $h =~ ^[0-9a-f]{64}$ ]] || { echo "herdr-$k: bad manifest" >&2; return 1; }
    sed -i -E "s/^(  version = \")[^\"]*/\1$v/; s/^(    sha256 = \")[^\"]*/\1$h/" "$f"
    echo "herdr-$k: $v"
  done
}

# `opencode` is a release tarball in pkgs/opencode.nix, not a flake input.
bump_opencode() {
  local v h
  read -r v h < <(curl -fsSL https://api.github.com/repos/sst/opencode/releases/latest \
    | jq -r '[(.tag_name | ltrimstr("v")),
              (.assets[] | select(.name == "opencode-linux-x64.tar.gz") | .digest | ltrimstr("sha256:"))] | @tsv')
  [[ $v =~ ^[0-9]+(\.[0-9]+)*$ && $h =~ ^[0-9a-f]{64}$ ]] || { echo "opencode: bad release info" >&2; return 1; }
  sed -i -E "s/^(  version = \")[^\"]*/\1$v/; s/^(    sha256 = \")[^\"]*/\1$h/" pkgs/opencode.nix
  echo "opencode: $v"
}

wants() { [ ${#UPDATE_INPUTS[@]} -eq 0 ] || [[ " ${UPDATE_INPUTS[*]} " == *" $1 "* ]]; }

if [ "$UPDATE" = 1 ]; then
  wants herdr && bump_herdr
  wants opencode && bump_opencode
  FLAKE_INPUTS=()
  for i in "${UPDATE_INPUTS[@]}"; do [ "$i" = opencode ] || FLAKE_INPUTS+=("$i"); done
  # An empty list would update every input, so skip when only opencode was named.
  if [ ${#UPDATE_INPUTS[@]} -eq 0 ] || [ ${#FLAKE_INPUTS[@]} -gt 0 ]; then
    nix flake update "${FLAKE_INPUTS[@]}"
  fi
fi

if [ "$ACTION" = "diff" ]; then
  out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
  nixos-rebuild build --flake "$CONFIG_DIR#$HOST" --out-link "$out/result" \
    --log-format internal-json -v "${EXTRA_ARGS[@]}" |& nom --json
  nix store diff-closures /run/current-system "$out/result"
  exit 0
fi

# Commit BEFORE sudo rebuild so Nix hashes a clean tree (rebuilding a dirty tree
# as root writes root-owned objects into .git/objects).
COMMITTED=0
if [ "$AUTO_COMMIT" = 1 ] && [ -n "$(git status --porcelain)" ]; then
  git add -A
  git --no-pager diff --cached
  git commit -q -m "switch: pending ($(date '+%Y-%m-%d %H:%M'))"
  COMMITTED=1
fi

# Prompt for sudo password before nom takes over the terminal. `sudo -v` asks
# even with NOPASSWD (the wheel rule still wants one), so try -n first.
sudo -n true 2>/dev/null || sudo -v

sudo nixos-rebuild "$ACTION" --flake "$CONFIG_DIR#$HOST" \
  --log-format internal-json -v "${EXTRA_ARGS[@]}" |& nom --json

if [ "$COMMITTED" = 1 ]; then
  GENERATION=$(sudo nix-env --list-generations --profile /nix/var/nix/profiles/system | tail -1 | awk '{print $1}')
  git commit -q --amend -m "switch: generation $GENERATION ($(date '+%Y-%m-%d %H:%M'))"
  git push origin main
elif [ "$ACTION" = "switch" ]; then
  echo "nixos-switch: nothing new to commit"
fi
