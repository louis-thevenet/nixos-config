{ pkgs, ... }:
{
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cpu;
    host = "127.0.0.1";
    openFirewall = false;
    # Never delete models installed interactively with `ollama pull`.
    syncModels = false;
    environmentVariables = {
      OLLAMA_NUM_PARALLEL = "1";
      OLLAMA_MAX_LOADED_MODELS = "1";
      OLLAMA_CONTEXT_LENGTH = "8192";
      OLLAMA_KEEP_ALIVE = "5m";
    };
  };
}
