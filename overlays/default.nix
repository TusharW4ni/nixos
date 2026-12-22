# Flake package overlays: single-input fast-bump pins and upstream workarounds.
#
# Why separate nixpkgs inputs exist:
#   - llm-agents      -> `ns -u llm-agents` bumps claude-code alone
#   - neovim          -> `ns -u neovim` bumps Neovim nightly (libghostty-vt :terminal)
{ inputs }:
final: prev:
let
  system = prev.stdenv.hostPlatform.system;
in
{
  claude-code = inputs.llm-agents.packages.${system}.claude-code;

  # Nightly package already ships the nvim.desktop compat copy that
  # nixpkgs' wrapNeovim expects.
  # ponytail: switch back to a nixpkgs pin once a stable release ships libghostty-vt (neovim#43184).
  neovim-unwrapped = inputs.neovim.packages.${system}.default;
}
