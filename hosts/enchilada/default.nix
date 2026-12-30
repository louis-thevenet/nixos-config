{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ../common/global
    ../common/optional/stylix.nix
    ./hardware-configuration.nix
    ./desktop.nix
    ./phone.nix
    ./sunshine.nix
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
    "uinput"
  ];
  mobile.waydroid = {
    enable = true;
    systemType = "GAPPS";
    defaultBrowser = "org.mozilla.firefox";
    inputMethod = {
      id = "com.android.inputmethod.latin/.LatinIME";
      subtypeId = 843948332; # French AZERTY (0x324da12c in LineageOS 20).
    };
    playStoreApps = [
      "com.discord"
      "io.element.android.x"
      "ch.protonmail.android"
      "com.instagram.android"
      "com.spotify.music"
      "org.mozilla.firefox"
    ];
    autofillService = "com.hegocre.nextcloudpasswords/.services.autofill.NCPAutofillService";
    apps."com.hegocre.nextcloudpasswords" = {
      versionCode = 57;
      apk = pkgs.fetchurl {
        url = "https://f-droid.org/repo/com.hegocre.nextcloudpasswords_57.apk";
        hash = "sha256-MaU+gt0sa9JFGWrGuqacTaL8tz3hszfLVu4jXE6rcsY=";
      };
    };
    apps."org.fdroid.fdroid" = {
      versionCode = 2000053;
      apk = pkgs.fetchurl {
        url = "https://f-droid.org/repo/org.fdroid.fdroid_2000053.apk";
        hash = "sha256-2sVaDRex7ffnKGtIz71wx8UvuzKgCvBixogwpDfEeVk=";
      };
    };
  };
  environment.systemPackages = [
    (pkgs.makeDesktopItem {
      name = "waydroid-firefox-browser";
      desktopName = "Firefox (Waydroid)";
      exec = "${lib.getExe config.virtualisation.waydroid.package} app intent android.intent.action.VIEW %u";
      icon = "web-browser";
      categories = [ "Network" "WebBrowser" ];
      mimeTypes = [ "x-scheme-handler/http" "x-scheme-handler/https" ];
      noDisplay = true;
    })
  ];
  xdg.mime.defaultApplications = {
    "x-scheme-handler/http" = "waydroid-firefox-browser.desktop";
    "x-scheme-handler/https" = "waydroid-firefox-browser.desktop";
  };
  services.desktopManager.phosh.user = "louis";
  system.stateVersion = lib.mkForce "26.11";
}
