{ lib, pkgs, ... }:
{
  imports = [
    ./global
    ./features
  ];

  home-config = {
    gui.kitty.enable = true;
    desktop.stylix.enable = true;
  };

  programs.opencode.enable = lib.mkForce false;

  # Apply GTK, wallpaper and terminal theming without GNOME Shell or KDE themes.
  stylix.targets = {
    gnome.colors.enable = false;
    kde.enable = false;
  };

  home.packages = with pkgs; [
    codex
    nautilus
    loupe
    gnome-contacts
    gnome-calendar
    gnome-clocks
    gnome-calculator
    gnome-maps
    gnome-weather
    gnome-text-editor
  ];
}
