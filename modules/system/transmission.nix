# BitTorrent: Transmission daemon (RPC on 127.0.0.1:9091) + stig TUI.
# stig itself is a user package in home/packages.nix. The daemon runs as
# tushar so downloads land in ~/Downloads with normal ownership.
{ ... }: {
  services.transmission = {
    enable = true;
    user = "tushar";
    group = "users";
    home = "/home/tushar";
    downloadDirPermissions = "755";
    settings = {
      download-dir = "/home/tushar/Downloads";
      incomplete-dir = "/home/tushar/Downloads/.incomplete";
      incomplete-dir-enabled = true;
      rpc-bind-address = "127.0.0.1";
      rpc-port = 9091;
      rpc-whitelist-enabled = true;
      rpc-whitelist = "127.0.0.1,::1";
      rpc-authentication-required = false;
    };
  };

  # nixpkgs' transmission module declares transmission-setup.service with
  # `PartOf=`/`Before=` but never pulls it in; without this the daemon fails
  # to start when the settings/download dirs don't exist yet.
  systemd.services.transmission.wants = [ "transmission-setup.service" ];
}