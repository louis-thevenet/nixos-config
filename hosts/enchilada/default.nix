{
  inputs,
  lib,
  ...
}:

{
  imports = [
    ../common/global
    ../common/optional/stylix.nix
    ./hardware-configuration.nix
    ./desktop.nix
    ./firefox.nix
    ./phone.nix
    ./sunshine.nix
    ./waydroid.nix
    ./sops.nix
  ];

  # Mobile NixOS manages the boot image and starts the active system profile.
  boot.loader = {
    systemd-boot.enable = lib.mkForce false;
    efi.canTouchEfiVariables = lib.mkForce false;
  };

  nix.registry.nixpkgs.flake = lib.mkForce inputs.nixpkgs-phone;
  users.users.louis.extraGroups = lib.mkForce [
    "wheel"
    "networkmanager"
    "feedbackd"
    "uinput"
  ];
  services.desktopManager.phosh.user = "louis";
  system.stateVersion = lib.mkForce "26.11";
}
