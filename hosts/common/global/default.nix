{ pkgs, ... }:
{
  imports = [
    ./user.nix
    ./locale.nix
    ./nix.nix
    ./nixpkgs.nix
    ./nh.nix
    ./openssh.nix
  ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  programs.fish.enable = true;

  console.keyMap = "fr";

  services.libinput.enable = true;
  security.rtkit.enable = true;
  environment.systemPackages = with pkgs; [ vim ];

  networking = {
    networkmanager.enable = true;
    firewall.enable = true;
  };
zramSwap = {
  enable = true;
  memoryPercent = 50;
  algorithm = "lz4";
  priority = 100;
};
  environment.pathsToLink = [
    "/share/xdg-desktop-portal"
    "/share/applications"
  ];
  documentation.man.cache.enable = false;

  system.stateVersion = "26.05";
}
