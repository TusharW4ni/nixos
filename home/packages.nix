# User-scoped packages installed for `tushar` across all hosts.
# System-wide packages live in hosts/common/default.nix.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # --- Core CLI & media utilities ---
    nix-output-monitor # `nom build`, `nom develop`, `nom shell`
    jq
    ripgrep
    fd
    lsof
    fzf # also used by Tab/Ctrl-F widgets in home/shell/zsh.nix
    unzip
    img2pdf # lossless PNG/JPEG -> PDF
    timg
    ffmpeg
    cmatrix
    # Wayland clipboard provider; required for nvim clipboard=unnamedplus (`+` register).
    wl-clipboard

    # --- Common tools that scripts and coding agents expect on PATH ---
    file
    openssl
    bc
    sqlite
    mariadb.client # `mysql`
    lazysql # DB TUI (postgres/mysql/sqlite); connections in ~/.config/lazysql
    dnsutils       # dig, nslookup
    psmisc         # killall, fuser, pstree
    usbutils       # lsusb
    # Only pactl: the full package adds pulseaudio units that compete with PipeWire.
    (writeShellScriptBin "pactl" ''exec ${pulseaudio}/bin/pactl "$@"'')
    imagemagick
    poppler-utils  # pdftotext, pdfinfo
    ssm-session-manager-plugin # AWS DB tunnels

    # --- Toolchains & cloud CLIs ---
    clang
    clang-tools # clangd, clang-format, clang-tidy
    python3     # required by Claude Code plugin hooks
    bun         # nix-patched runtime for `bunx` / `bun add -g`
    nodejs_24   # LTS node/npm/npx
    awscli2
    bitwarden-cli
    # Playwright CLI wired to nixpkgs' own browsers (incl. WebKit).
    playwright-test

    # --- Desktop & creative apps ---
    stig # TUI for the Transmission daemon (modules/system/transmission.nix)
    obsidian
    (anki.withAddons [ ankiAddons.anki-connect ])
    freecad
    blender
    antigravity-ide # unfree VS Code fork (`ns -u nixpkgs` to bump)
    z-library-desktop

    # --- Coding agents (llm-agents overlay, overlays/default.nix) ---
    pi-coding-agent # also drives treechat.nvim via `pi --mode rpc`
    herdr
    herdr-app
    herdr-core # `hc`; herdr-app also finds it on its own PATH
    collie # phone PWA for herdr panes over Tailscale
  ];
}
