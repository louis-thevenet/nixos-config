{ pkgs, ... }:

{
  services.desktopManager.phosh = {
    enable = true;
    group = "users";
  };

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
