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
  ];
}
