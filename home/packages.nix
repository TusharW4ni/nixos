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
    fzf # also used by Tab/Ctrl-F widgets in home/shell/bash.nix
    unzip
    img2pdf # lossless PNG/JPEG -> PDF
    timg
    ffmpeg
    cmatrix
    # Wayland clipboard provider; required for nvim clipboard=unnamedplus (`+` register).
    wl-clipboard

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
