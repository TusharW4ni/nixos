{ ... }: {
  # DisplayLink (Dell D6000 dock, USB 17e9:6006). Loads the evdi kernel module
  # and runs DisplayLinkManager (dlm.service, started by udev on plug-in).
  # The driver zip is unfree and not downloadable by Nix; on a fresh machine
  # prefetch it once with the nix-prefetch-url command the build error prints.
  services.xserver.videoDrivers = [ "displaylink" "modesetting" ];

  # The dock's USB3 link power management is flaky: "disable of device-initiated
  # U1 failed" followed by a full dock reset, which blanks the monitor for a few
  # seconds. Quirk "k" = USB_QUIRK_NO_LPM. Takes effect on next boot or replug.
  boot.kernelParams = [ "usbcore.quirks=17e9:6006:k" ];

  # Wake from suspend when the dock is plugged in. Root-hub wakeup makes the
  # xHCI controller wake on any USB connect/disconnect, not just the dock;
  # logind re-suspends after its lid holdoff if the lid is closed and undocked.
  services.udev.extraRules = ''
    ACTION!="remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="1d6b", ATTR{power/wakeup}="enabled"
  '';
}
