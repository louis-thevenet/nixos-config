{ lib, pkgs, ... }:
{
  imports = [
    ./global
    ./features
  ];

  disabledModules = [ ./features/dev/yazelix.nix ];
  # Keep the fonts otherwise provided by the Yazelix module.
  home.packages = [ pkgs.noto-fonts ];

  home-config = {
    cli.commonTools.enable = true;
    dev.devTools.enable = true;
    gui.kitty.enable = true;
    desktop.stylix.enable = true;
  };

  dconf.settings."org/gnome/desktop/input-sources".sources = [
    (lib.hm.gvariant.mkTuple [ "xkb" "fr" ])
  ];

  # Apply GTK, wallpaper and terminal theming without GNOME Shell or KDE themes.
  stylix.targets = {
    gnome.colors.enable = false;
    kde.enable = false;
  };
}
