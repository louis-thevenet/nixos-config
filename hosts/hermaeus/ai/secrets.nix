{ config, ... }:
let
  network = import ../../common/ai-network.nix;
in
{
  sops.secrets = {
    ai-webui-secret-key = {
      sopsFile = ../secrets.yaml;
    };
    ai-admin-password = {
      sopsFile = ../secrets.yaml;
    };
    ai-terminal-api-key = {
      sopsFile = ../secrets.yaml;
    };
  };

  # Only placeholders enter the store; sops-nix renders the real files in /run.
  # Use hex values for keys and a single-line password without double quotes
  # or backslashes (EnvironmentFile syntax).
  sops.templates."ai-webui.env" = {
    restartUnits = [ "open-webui.service" ];
    content = ''
      WEBUI_SECRET_KEY=${config.sops.placeholder.ai-webui-secret-key}
      WEBUI_ADMIN_PASSWORD="${config.sops.placeholder.ai-admin-password}"
      TERMINAL_SERVER_CONNECTIONS='${
        builtins.toJSON [
          {
            id = "hermaeus-codex";
            name = "Hermaeus — Codex (isolated)";
            url = "http://${network.terminal}:8000";
            auth_type = "bearer";
            key = config.sops.placeholder.ai-terminal-api-key;
            enabled = true;
            config.access_grants = [ ];
          }
        ]
      }'
    '';
  };
  sops.templates."ai-terminal.env" = {
    # A bind mount refers to the previous inode after an atomic secret update.
    # Restart the container to remount the freshly rendered credentials.
    restartUnits = [ "container@ai-terminal.service" ];
    content = ''
      OPEN_TERMINAL_API_KEY=${config.sops.placeholder.ai-terminal-api-key}
    '';
  };
}
