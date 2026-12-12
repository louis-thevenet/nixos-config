{
  config,
  lib,
  pkgs,
  ...
}:
let
  network = import ../../common/ai-network.nix;
in
{
  imports = [
    ../../common/optional/ollama.nix
    ./proxy.nix
    ./secrets.nix
    ./terminal.nix
    ./web-search.nix
  ];

  hardware.graphics.enable = true;
  services.ollama = {
    package = lib.mkForce pkgs.ollama-vulkan;
    environmentVariables.OLLAMA_IGPU_ENABLE = "1";
    loadModels = [ "qwen3:4b" ];
  };
  systemd.services.ollama.serviceConfig = {
    CPUWeight = 20;
    MemoryHigh = "6G";
    MemoryMax = "8G";
  };

  services.open-webui = {
    enable = true;
    host = "127.0.0.1";
    port = 8080;
    stateDir = "/var/lib/open-webui";
    openFirewall = false;
    environmentFile = config.sops.templates."ai-webui.env".path;
    environment = {
      WEBUI_URL = "https://${network.domain}";
      WEBUI_ADMIN_EMAIL = "louis.thevenet@proton.me";
      WEBUI_AUTH = "True";
      ENABLE_SIGNUP = "False";
      ENABLE_PASSWORD_VALIDATION = "True";
      WEBUI_SESSION_COOKIE_SECURE = "True";
      WEBUI_AUTH_COOKIE_SECURE = "True";
      WEBUI_SESSION_COOKIE_SAME_SITE = "lax";
      WEBUI_AUTH_COOKIE_SAME_SITE = "lax";
      JWT_EXPIRES_IN = "1d";
      CORS_ALLOW_ORIGIN = "https://${network.domain}";
      FORWARDED_ALLOW_IPS = "127.0.0.1";

      # Instance settings come from Nix; user data remains persistent.
      ENABLE_PERSISTENT_CONFIG = "False";
      ENABLE_OLLAMA_API = "True";
      ENABLE_OPENAI_API = "False";
      # The private Nginx hop bounds TCP connection time as well as discovery.
      OLLAMA_BASE_URLS = "http://127.0.0.1:11434;http://127.0.0.1:${toString network.magnusProxyPort}";
      OLLAMA_API_CONFIGS = builtins.toJSON {
        "0" = {
          enable = true;
          prefix_id = "hermaeus";
          model_ids = [ ];
        };
        "1" = {
          enable = true;
          prefix_id = "magnus";
          model_ids = [ ];
        };
      };
      ENABLE_BASE_MODELS_CACHE = "False";
      # aiocache: 0 means no expiration. Use 1s, never 0, for discovery.
      MODELS_CACHE_TTL = "1";
      AIOHTTP_CLIENT_TIMEOUT_MODEL_LIST = "2";
      AIOHTTP_CLIENT_TIMEOUT = "600";
      ENABLE_EVALUATION_ARENA_MODELS = "False";

      ENABLE_TOOL_SERVERS = "True";
      # Optional MCP connections, declared here or in a SOPS template.
      TOOL_SERVER_CONNECTIONS = builtins.toJSON [ ];
      # In-process Python extensions have the server's credentials: disable them.
      ENABLE_TOOLS = "False";
      ENABLE_CODE_EXECUTION = "False";
      ENABLE_CODE_INTERPRETER = "False";
      USER_PERMISSIONS_WORKSPACE_TOOLS_ACCESS = "False";
      USER_PERMISSIONS_WORKSPACE_TOOLS_IMPORT = "False";
      USER_PERMISSIONS_FEATURES_CODE_INTERPRETER = "False";
      USER_PERMISSIONS_FEATURES_SUBAGENTS = "False";
      ENABLE_COMMUNITY_SHARING = "False";
      SCARF_NO_ANALYTICS = "True";
      DO_NOT_TRACK = "True";
      ANONYMIZED_TELEMETRY = "False";
    };
  };

  # No dependency on Magnus, and model downloads do not block WebUI startup.
  systemd.services.open-webui = {
    wants = [ "ollama.service" ];
    after = [ "ollama.service" ];
    serviceConfig = {
      ProtectSystem = "strict";
      NoNewPrivileges = true;
      ReadWritePaths = [ config.services.open-webui.stateDir ];
    };
  };
}
