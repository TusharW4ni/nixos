# Shared Home Manager entrypoint for user `tushar` across all hosts.
# Host-specific desktop/package layers live in home/hosts/{vivobook,latitude}.nix.
{ ... }: {
  imports = [
    ./packages.nix
    ./programs.nix
    ./scripts.nix
    ./shell/bash.nix
    ./shell/omp.nix
    ./editor
  ];

  home.username = "tushar";
  home.homeDirectory = "/home/tushar";
  home.stateVersion = "26.05";

  # Declaratively keep imperative tool dirs on PATH (`bun add -g`, `curl | bash` wrappers).
  home.sessionPath = [ "$HOME/.bun/bin" "$HOME/.local/bin" ];

  programs.home-manager.enable = true;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
}
