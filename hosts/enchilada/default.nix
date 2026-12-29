{ inputs, lib, pkgs, ... }:

{
  imports = [
    ../common/global
    ../common/optional/stylix.nix
    ./hardware-configuration.nix
    ./desktop.nix
    ./phone.nix
    ../../modules/nixos/waydroid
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
  ];
  mobile.waydroid = {
    enable = true;
    systemType = "GAPPS";
    playStoreApps = [ "com.discord" ];
    apps."org.fdroid.fdroid" = {
      versionCode = 2000053;
      apk = pkgs.fetchurl {
        url = "https://f-droid.org/repo/org.fdroid.fdroid_2000053.apk";
        hash = "sha256-2sVaDRex7ffnKGtIz71wx8UvuzKgCvBixogwpDfEeVk=";
      };
    };
  };
  services.desktopManager.phosh.user = "louis";
  system.stateVersion = lib.mkForce "26.11";
}
