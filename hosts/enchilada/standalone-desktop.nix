{ lib, pkgs, ... }:

{
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "kitty.desktop" ];
  };

  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/input-sources".sources = [
          (lib.gvariant.mkTuple [ "xkb" "fr" ])
        ];
        "mobi/phosh/osk/terminal".shortcuts = [
          "<ctrl>"
          "<alt>"
          "Left"
          "Down"
          "Up"
          "Right"
          "<ctrl>r"
          "Home"
          "End"
          "<ctrl>w"
          "<alt>b"
          "<alt>f"
          "<ctrl>v"
          "<ctrl>c"
          "<ctrl><shift>v"
          "<ctrl><shift>c"
          "Menu"
        ];
      };
    }
  ];

  environment.systemPackages = with pkgs; [
    git
    vim
    htop
    usbutils
    pciutils
    alsa-utils
    kitty
    firefox

    # Install D-Bus activation files with the system so Phosh can launch
    # these apps independently of Home Manager profile switches.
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
