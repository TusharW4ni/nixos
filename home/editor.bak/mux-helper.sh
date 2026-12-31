# mux-helper.sh — shell side of the Neovim multiplexer (see mux.lua).
# Installed as a multi-call binary: e, s, vs, t, vw, vws, vwp, vc, vp, vcd, vpwd, mux-edit.
set -euo pipefail

prog="${0##*/}"

# $EDITOR wrapper: blocking edit in the parent server, or a normal nvim outside it.
if [ "$prog" = "mux-edit" ]; then
  if [ -n "${NVIM:-}" ]; then
    exec nvr --servername "$NVIM" --remote-wait "$@"
  fi
  exec nvim "$@"
fi

if [ -z "${NVIM:-}" ]; then
  echo "mux: \$NVIM is not set (run this inside a Neovim :terminal)" >&2
  exit 1
fi

b64() { printf '%s' "$1" | base64 -w0; }

rpc() { nvim --server "$NVIM" --remote-expr "$1"; }

abs_path() {
  local p="$1"
  case "$p" in
    /*) ;;
    *) p="$PWD/$p" ;;
  esac
  realpath -m -- "$p"
}

# remote <op> <comma-separated vimscript args> — call MuxRemote, print any error text.
remote() {
  local out
  out=$(rpc "MuxRemote('$1', $2)")
  if [ -n "$out" ]; then
    printf '%s\n' "$out" >&2
    return 1
  fi
}

open_how() {
  local how="$1" file="${2:-}"
  if [ -z "$file" ]; then
    echo "usage: $prog <file>" >&2
    exit 2
  fi
  local abs
  abs=$(abs_path "$file")
  remote open "'$how', '$(b64 "$abs")'"
}

win_open() {
  local split="$1" n="${2:-}" file="${3:-}"
  if [ -z "$n" ] || [ -z "$file" ]; then
    echo "usage: $prog <win> <file|->" >&2
    exit 2
  fi
  if [ "$file" = "-" ]; then
    local data
    data=$(base64 -w0)
    if [ "$split" = 1 ]; then
      remote split_stdin "'$n', '$data'"
    else
      remote open_stdin "'$n', '$data'"
    fi
  else
    local abs
    abs=$(abs_path "$file")
    if [ "$split" = 1 ]; then
      remote split_win "'$n', '$(b64 "$abs")'"
    else
      remote open_win "'$n', '$(b64 "$abs")'"
    fi
  fi
}

check_reg() {
  local reg="${1:-\"}"
  if [ -z "$reg" ]; then reg='"'; fi
  if [ "${#reg}" -ne 1 ] || [ "$reg" = "'" ]; then
    echo "mux: invalid register '$reg'" >&2
    exit 2
  fi
  printf '%s' "$reg"
}

case "$prog" in
  e) open_how current "${1:-}" ;;
  s) open_how split "${1:-}" ;;
  vs) open_how vsplit "${1:-}" ;;
  t) open_how tab "${1:-}" ;;
  vw) win_open 0 "${1:-}" "${2:-}" ;;
  vws) win_open 1 "${1:-}" "${2:-}" ;;
  vwp)
    if [ -z "${1:-}" ]; then
      echo "usage: vwp <win>" >&2
      exit 2
    fi
    rpc "MuxRemote('get_text', '$1')"
    ;;
  vc)
    reg=$(check_reg "${1:-}")
    data=$(base64 -w0)
    remote vc "'$reg', '$data'"
    ;;
  vp)
    reg=$(check_reg "${1:-}")
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    rpc "MuxRemote('vp', '$reg')" >"$tmp"
    cat "$tmp"
    # remote-expr prints values verbatim; add a newline if the register lacks one.
    if [ -s "$tmp" ] && [ -n "$(tail -c1 "$tmp")" ]; then
      printf '\n'
    fi
    ;;
  vcd)
    abs=$(abs_path "${1:-$PWD}")
    remote vcd "'$(b64 "$abs")'"
    ;;
  vpwd)
    printf '%s\n' "$(rpc "MuxRemote('vpwd')")"
    ;;
  *)
    echo "mux: unknown command '$prog'" >&2
    exit 2
    ;;
esac
