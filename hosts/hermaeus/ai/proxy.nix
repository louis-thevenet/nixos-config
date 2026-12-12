{ ... }:
let
  network = import ../../common/ai-network.nix;
in
{
  services.nginx = {
    recommendedTlsSettings = true;
    commonHttpConfig = ''
      # Rate-limit credential attempts, not streaming responses or WebSockets.
      limit_req_zone $binary_remote_addr zone=ai_login:10m rate=5r/m;
    '';
    # Open WebUI 0.13.4 has a model-list timeout but no separate inference
    # connect timeout. Reuse Nginx to bound TCP setup without shortening replies.
    virtualHosts."ollama-magnus-internal" = {
      listen = [
        {
          addr = "127.0.0.1";
          port = network.magnusProxyPort;
        }
      ];
      locations."/" = {
        proxyPass = "http://${network.magnus}:11434";
        extraConfig = ''
          proxy_connect_timeout 2s;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          proxy_buffering off;
          proxy_cache off;
        '';
      };
    };
    virtualHosts.${network.domain} = {
      enableACME = true;
      forceSSL = true;
      extraConfig = ''
        client_max_body_size 32m;
        add_header Strict-Transport-Security "max-age=31536000" always;
        add_header X-Content-Type-Options nosniff always;
        add_header Referrer-Policy same-origin always;
      '';
      locations = {
        "/" = {
          proxyPass = "http://127.0.0.1:8080";
          recommendedProxySettings = true;
          proxyWebsockets = true;
          extraConfig = ''
            proxy_buffering off;
            proxy_cache off;
            proxy_read_timeout 600s;
            proxy_send_timeout 600s;
            proxy_connect_timeout 3s;
          '';
        };
        # Includes trailing slashes and future password-auth routes as well.
        "~ ^/api/v1/auths/(signin|signup|ldap)(/|$)" = {
          proxyPass = "http://127.0.0.1:8080";
          recommendedProxySettings = true;
          extraConfig = ''
            limit_req zone=ai_login burst=5 nodelay;
            limit_req_status 429;
            proxy_connect_timeout 3s;
          '';
        };
      };
    };
  };
}
