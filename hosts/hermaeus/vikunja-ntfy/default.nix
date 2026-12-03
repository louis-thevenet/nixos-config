{ config, pkgs, ... }:
{
  sops.secrets = {
    "vikunja-ntfy/webhook-secret" = {
      sopsFile = ../secrets.yaml;
      restartUnits = [ "vikunja-ntfy.service" ];
    };
    "vikunja-ntfy/password" = {
      sopsFile = ../secrets.yaml;
      restartUnits = [ "vikunja-ntfy.service" ];
    };
    "vikunja-ntfy/ntfy-environment" = {
      sopsFile = ../secrets.yaml;
      restartUnits = [ "ntfy-sh.service" ];
    };
  };

  # Provision only this publisher; existing ntfy users remain managed separately.
  services.ntfy-sh = {
    environmentFile = config.sops.secrets."vikunja-ntfy/ntfy-environment".path;
    settings.auth-access = [ "vikunja:vikunja-events:write-only" ];
  };

  systemd.services.vikunja-ntfy = {
    description = "Signed Vikunja webhooks to ntfy";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" "ntfy-sh.service" ];
    wants = [ "network-online.target" "ntfy-sh.service" ];
    environment = {
      NTFY_URL = "http://${config.services.ntfy-sh.settings.listen-http}";
      NTFY_TOPIC = "vikunja-events";
      NTFY_USER = "vikunja";
    };
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 ${./receiver.py}";
      LoadCredential = [
        "password:${config.sops.secrets."vikunja-ntfy/password".path}"
        "webhook_secret:${config.sops.secrets."vikunja-ntfy/webhook-secret".path}"
      ];
      DynamicUser = true;
      StateDirectory = "vikunja-ntfy";
      StateDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = 5;
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
      UMask = "0077";
    };
  };

  services.nginx.virtualHosts."tasks.ltvnt.com".locations =
    let
      webhook = {
        proxyPass = "http://127.0.0.1:3457";
        extraConfig = ''
          client_max_body_size 1m;
          proxy_connect_timeout 5s;
          proxy_read_timeout 15s;
        '';
      };
    in
    {
      "= /vikunja-ntfy" = webhook;
      # Existing project webhook registrations keep working during migration.
      "= /vikunja-matrix" = webhook;
    };
}
