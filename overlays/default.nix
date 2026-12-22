# Flake package overlays: single-input fast-bump pins and upstream workarounds.
#
# Why separate nixpkgs inputs exist:
#   - llm-agents      -> `ns -u llm-agents` bumps claude-code, omp, opencode, pi, herdr*, collie together
#   - neovim          -> `ns -u neovim` bumps Neovim nightly (libghostty-vt :terminal)
{ inputs }:
final: prev:
let
  system = prev.stdenv.hostPlatform.system;
  llm = inputs.llm-agents.packages.${system};
in
{
  inherit (llm) claude-code omp opencode herdr herdr-core herdr-app collie;
  pi-coding-agent = llm.pi;

  # Nightly package already ships the nvim.desktop compat copy that
  # nixpkgs' wrapNeovim expects.
  # ponytail: switch back to a nixpkgs pin once a stable release ships libghostty-vt (neovim#43184).
  neovim-unwrapped = inputs.neovim.packages.${system}.default;
}
