{ config, ... }:
{
  sops.secrets.nix-cache-signing-key = {
    sopsFile = ./secrets.yaml;
    restartUnits = [ "harmonia.service" ];
  };

  nix.settings = {
    min-free = 10 * 1024 * 1024 * 1024;
    max-free = 30 * 1024 * 1024 * 1024;
  };

  services = {
    harmonia.cache = {
      enable = true;
      signKeyPaths = [ config.sops.secrets.nix-cache-signing-key.path ];
      settings.bind = "127.0.0.1:5000";
    };

    nginx.virtualHosts."nix.ltvnt.com" = {
      enableACME = true;
      forceSSL = true;
      locations."/".proxyPass = "http://127.0.0.1:5000";
    };
  };
}
