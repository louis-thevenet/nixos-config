{ config, lib, ... }:

let
  cfg = config.services.sunshine;
  ports = {
    allowedTCPPorts = map (offset: cfg.settings.port + offset) [ (-5) 0 21 ];
    allowedUDPPorts = map (offset: cfg.settings.port + offset) [ 9 10 11 13 21 ];
  };
in
{
  options.services.sunshine.streamingInterfaces = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Interfaces allowed to receive Moonlight streams. An empty list opens the streaming ports on all interfaces.";
  };

  config = lib.mkIf cfg.enable {
    services.sunshine = {
      autoStart = lib.mkDefault true;
      openFirewall = false;
      settings = {
        sunshine_name = lib.mkDefault config.networking.hostName;
        upnp = "disabled";
        origin_web_ui_allowed = "pc";
        wan_encryption_mode = 2;
      };
    };

    users.users.louis.extraGroups = [ "uinput" ];

    # Open only streaming ports. The administrative web UI stays local.
    networking.firewall =
      if cfg.streamingInterfaces == [ ] then
        ports
      else
        {
          interfaces = lib.genAttrs cfg.streamingInterfaces (_: ports);
        };
  };
}
