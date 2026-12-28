{ lib, ... }: {
  # Google Drive via rclone (home/desktop/rclone.nix). One OAuth token per
  # account is an agenix secret owned by tushar, decrypted at activation
  # before the user's rclone services start.
  programs.fuse.enable = true;

  age.secrets = lib.genAttrs
    [ "rclone-gdrive-personal-token" "rclone-gdrive-study-token" ]
    (name: {
      file = ../../secrets/${name}.age;
      owner = "tushar";
      group = "users";
      mode = "0400";
    });
}
