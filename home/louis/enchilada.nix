{ pkgs, ... }:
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

  # Phosh monitors the user applications directory across system switches.
  # Use the upstream desktop ID so the two entries collapse into one.
  xdg.dataFile."applications/Waydroid.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Waydroid
    Comment=Open the Android home screen
    Exec=/run/current-system/sw/bin/waydroid show-full-ui
    Icon=waydroid
    Categories=Utility;
    X-Purism-FormFactor=Workstation;Mobile;
    Actions=stop;

    [Desktop Action stop]
    Name=Stop Android
    Exec=/run/current-system/sw/bin/waydroid session stop
  '';

  # Apply GTK, wallpaper and terminal theming without GNOME Shell or KDE themes.
  stylix.targets = {
    gnome.colors.enable = false;
    kde.enable = false;
  };
}
