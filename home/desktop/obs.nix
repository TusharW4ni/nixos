# OBS Studio: 1080p60 recording to ~/ss/vids with the iGPU's H.264 encoder.
# For quick clips without scenes, `screenrec` (hyprland.nix) stays the tool.
{ pkgs, lib, config, ... }:
let
  audio = name: id: {
    inherit name id;
    settings.device_id = "default"; # follows the PipeWire default device
    mixers = 255;
  };

  scene = {
    name = "Default";
    current_scene = "Screen";
    current_program_scene = "Screen";
    scene_order = [ { name = "Screen"; } ];
    DesktopAudioDevice1 = audio "Desktop Audio" "pulse_output_capture";
    AuxAudioDevice1 = audio "Mic" "pulse_input_capture";
    sources = [
      {
        name = "Screen Capture";
        id = "pipewire-screen-capture-source";
        uuid = "5c0b7a52-6f0e-4f0c-9a55-0b5d3c1e7a01";
        settings.ShowCursor = true;
      }
      {
        name = "Screen";
        id = "scene";
        settings = {
          id_counter = 1;
          items = [ {
            name = "Screen Capture";
            source_uuid = "5c0b7a52-6f0e-4f0c-9a55-0b5d3c1e7a01";
            id = 1;
            visible = true;
            # Fit whatever screen or window is picked into the 1080p canvas.
            bounds_type = 2;
            bounds = { x = 1920.0; y = 1080.0; };
          } ];
        };
      }
    ];
  };

  seed = pkgs.linkFarm "obs-studio-seed" {
    "user.ini" = pkgs.writeText "user.ini" (lib.generators.toINI { } {
      General.FirstRun = true; # skips the setup wizard
      Basic = {
        Profile = "Default";
        ProfileDir = "Default";
        SceneCollection = "Default";
        SceneCollectionFile = "Default";
      };
    });
    "basic/profiles/Default/basic.ini" = pkgs.writeText "basic.ini" (lib.generators.toINI { } {
      General.Name = "Default";
      Output.Mode = "Advanced"; # Simple mode has no VA-API encoder
      AdvOut = {
        RecType = "Standard";
        RecFilePath = "${config.home.homeDirectory}/ss/vids";
        RecFormat2 = "mkv"; # survives a crash, unlike mp4
        RecEncoder = "ffmpeg_vaapi_tex";
        RecTracks = 1;
      };
      Video = {
        BaseCX = 1920;
        BaseCY = 1080;
        OutputCX = 1920;
        OutputCY = 1080;
        FPSType = 0;
        FPSCommon = 60;
      };
    });
    "basic/profiles/Default/recordEncoder.json" = pkgs.writeText "recordEncoder.json" (builtins.toJSON {
      vaapi_device = "/dev/dri/renderD128";
      rate_control = "CQP";
      qp = 20;
    });
    "basic/scenes/Default.json" = pkgs.writeText "Default.json" (builtins.toJSON scene);
  };
in
{
  programs.obs-studio.enable = true;

  # OBS rewrites its own config, so these are starting values, not managed files:
  # copied only when ~/.config/obs-studio does not exist. To reset or pick up
  # edits made here, delete that directory and switch.
  home.activation.seedObs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "${config.xdg.configHome}/obs-studio" ]; then
      run cp -rL --no-preserve=mode ${seed} "${config.xdg.configHome}/obs-studio"
    fi
  '';
}
