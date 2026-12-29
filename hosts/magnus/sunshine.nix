{ pkgs, ... }:
{
  imports = [ ../common/optional/sunshine.nix ];

  services.sunshine = {
    enable = true;
    # Niri requires DRM/KMS capture on Wayland.
    capSysAdmin = true;
    settings = {
      sunshine_name = "Magnus";
      capture = "kms";
      encoder = "vaapi";
    };
    applications.apps = [
      {
        name = "Desktop";
        image-path = "desktop.png";
      }
      {
        name = "Steam Big Picture";
        image-path = "steam.png";
        # Launch through the user manager without inheriting Sunshine's capability.
        detached = [
          "${pkgs.systemd}/bin/systemd-run --user --collect --no-block ${pkgs.steam}/bin/steam steam://open/bigpicture"
        ];
      }
    ];
  };
}
