{ config, ... }:
{
  services.searx = {
    enable = true;
    openFirewall = false;
    configureUwsgi = true;
    environmentFile = config.sops.templates."ai-searx.env".path;
    uwsgiConfig = {
      http = "127.0.0.1:8888";
      disable-logging = true;
      processes = 1;
      threads = 2;
      env = [
        "SEARXNG_SETTINGS_PATH=${config.services.searx.settingsPath}"
        "TMPDIR=/var/cache/searxng"
      ];
    };
    settings = {
      use_default_settings.engines.keep_only = [
        "duckduckgo"
        "bing"
        "brave"
      ];
      server = {
        secret_key = "$SEARX_SECRET_KEY";
        limiter = false;
        image_proxy = false;
      };
      search.formats = [
        "html"
        "json"
      ];
      outgoing = {
        request_timeout = 5;
        max_request_timeout = 10;
      };
    };
  };

  # SearXNG creates SQLite caches under Python's temporary directory. Give the
  # vassal its own writable location instead of sharing /tmp with other users.
  systemd.tmpfiles.rules = [ "d /var/cache/searxng 0700 searx searx -" ];

  services.open-webui.environment = {
    ENABLE_WEB_SEARCH = "True";
    WEB_SEARCH_ENGINE = "searxng";
    SEARXNG_QUERY_URL = "http://127.0.0.1:8888/search";
    WEB_SEARCH_RESULT_COUNT = "3";
    WEB_SEARCH_CONCURRENT_REQUESTS = "1";
    WEB_LOADER_CONCURRENT_REQUESTS = "2";
    ENABLE_LOCAL_WEB_FETCH = "False";
  };

  sops.secrets.ai-searx-secret-key.sopsFile = ../secrets.yaml;
  sops.templates."ai-searx.env" = {
    restartUnits = [
      "searx-init.service"
      "uwsgi.service"
    ];
    content = ''
      SEARX_SECRET_KEY=${config.sops.placeholder.ai-searx-secret-key}
    '';
  };
}
