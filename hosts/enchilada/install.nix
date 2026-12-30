{ inputs, lib, pkgs, ... }:

{
  imports = [
    ../common/global/nix.nix
    ../common/global/nixpkgs.nix
    ../common/global/locale.nix
    ../common/global/nh.nix
    ./hardware-configuration.nix
    ./desktop.nix
    ./standalone-desktop.nix
  ];

  # A fresh image must boot before the device has its SOPS identity.
  nix.registry.nixpkgs.flake = lib.mkForce inputs.nixpkgs-phone;
  networking.networkmanager.enable = true;
  services.openssh.enable = true;
  services.desktopManager.phosh.user = "louis";
  users.users.louis = {
    isNormalUser = true;
    initialPassword = "1234";
    extraGroups = [ "wheel" "networkmanager" ];
  };
  environment.systemPackages = [ pkgs.age ];
  system.stateVersion = "26.11";
}
