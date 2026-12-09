{ ... }: {
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # The `dnd` script mutes Slack/Discord streams. Don't let WirePlumber
    # remember that mute, or they'd stay silent after DND ends.
    wireplumber.extraConfig."90-dnd-apps" = {
      "stream.rules" = [{
        matches = [
          { "application.process.binary" = "slack"; }
          { "application.process.binary" = ".Discord-wrapped"; }
        ];
        actions.update-props."state.restore-props" = false;
      }];
    };

    # Brio webcam mic as default input. The WH-CH720N has no mic over its
    # 3.5mm cable, so the dock's headset jack only picks up hum. Outranks the
    # D6000 mic (priority 2109).
    wireplumber.extraConfig."91-default-mic" = {
      "monitor.alsa.rules" = [{
        matches = [{ "node.name" = "~alsa_input.usb-046d_Brio_101.*"; }];
        actions.update-props."priority.session" = 3000;
      }];
    };
  };
}
