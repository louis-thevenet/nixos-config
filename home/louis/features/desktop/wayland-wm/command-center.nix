{ config, lib, ... }:
{
  programs.command-center = lib.mkIf config.home-config.desktop.wayland.enable {
    enable = true;
    integrations.niri.enable = config.home-config.desktop.wayland.niri.enable;
    integrations.notifications.enable = true;
    theme = with config.lib.stylix.colors; {
      font = config.stylix.fonts.monospace.name;
      background = "#${base00}";
      surface = "#${base01}";
      foreground = "#${base05}";
      muted = "#${base04}";
      accent = "#${base0D}";
    };
    settings.webEngines = builtins.fromJSON (builtins.readFile ./web-search-engines.json);
  };
}
