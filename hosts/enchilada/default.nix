{ inputs, lib, ... }:

{
  imports = [
    ../common/global
    ./hardware-configuration.nix
    ./desktop.nix
    ./sops.nix
  ];

  # Mobile NixOS manages the boot image and starts the active system profile.
  boot.loader = {
    systemd-boot.enable = lib.mkForce false;
    efi.canTouchEfiVariables = lib.mkForce false;
  };

  nix.registry.nixpkgs.flake = lib.mkForce inputs.nixpkgs-phone;
  users.users.louis.extraGroups = lib.mkForce [ "wheel" "networkmanager" ];
  services.desktopManager.phosh.user = "louis";
  system.stateVersion = lib.mkForce "26.11";
}
