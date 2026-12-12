{ pkgs, ... }:
{
  services.sunshine = {
    enable = true;
    autoStart = true;
    # Niri requires DRM/KMS capture on Wayland.
    capSysAdmin = true;
    # Open only the streaming ports below, keeping the web UI local.
    openFirewall = false;
    settings = {
      sunshine_name = "Magnus";
      capture = "kms";
      encoder = "vaapi";
      port = 47989;
      upnp = "disabled";
      origin_web_ui_allowed = "pc";
      wan_encryption_mode = 2;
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

  hardware.uinput.enable = true;
  users.users.louis.extraGroups = [ "uinput" ];

  # Same ports must be forwarded on the router; never forward TCP 47990.
  networking.firewall = {
    allowedTCPPorts = [
      47984
      47989
      48010
    ];
    allowedUDPPorts = [
      47998
      47999
      48000
      48002
      48010
    ];
  };
}
