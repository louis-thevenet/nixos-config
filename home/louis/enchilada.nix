{ lib, pkgs, ... }:
{
  imports = [
    ./global
    ./features
  ];

  home-config = {
    cli.commonTools.enable = true;
    dev.devTools.enable = true;
    gui.kitty.enable = true;
    desktop.stylix.enable = true;
  };

  programs.opencode.enable = lib.mkForce false;

  # Apply GTK, wallpaper and terminal theming without GNOME Shell or KDE themes.
  stylix.targets = {
    gnome.colors.enable = false;
    kde.enable = false;
  };
}
