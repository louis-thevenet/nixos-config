{ config, lib, pkgs, ... }:

{
  imports = [ ../../modules/nixos/waydroid ./waydroid-camera.nix ];

  mobile.waydroid = {
    enable = true;
    systemType = "VANILLA";
    # Keep Android running for background push notifications while the host is awake.
    properties."persist.waydroid.suspend" = "false";
    apps."com.google.android.gms" = {
      versionCode = 252432038;
      apk = pkgs.fetchurl {
        url = "https://github.com/microg/GmsCore/releases/download/v0.3.19.252432/com.google.android.gms-252432038.apk";
        sha256 = "9538d04e2a9dec0d4bc6bf1fdc6f10fa1d538633b5c2bef828f4225ab3fe2390";
      };
    };
    apps."com.android.vending" = {
      versionCode = 85222538;
      apk = pkgs.fetchurl {
        url = "https://github.com/microg/GmsCore/releases/download/v0.3.19.252432/com.android.vending-85222538.apk";
        sha256 = "8d4cd000ea32321e6a26f5aa81781d38f9a245420a46061122564b7d284fc82e";
      };
    };
    feedbackProfileUser = "louis";
    # Avoid SurfaceFlinger's SkiaGL import abort while retaining Mesa acceleration.
    # https://github.com/waydroid/waydroid/issues/2339
    properties."debug.renderengine.backend" = "threaded";
    # Repair the single-fd YV12 layout reported to Mesa by minigbm.
    # https://github.com/waydroid/waydroid/issues/2454
    fixYv12Import = true;
    # Instagram's background warming broadcast times out across LXC freeze/thaw.
    componentStates."com.instagram.android/com.instagram.util.startup.appwarmer.KeepWarmReceiver" = "disabled";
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
      "com.whatsapp"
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
      exec = "${pkgs.writeShellScript "waydroid-firefox" ''
        exec ${lib.getExe config.virtualisation.waydroid.package} app intent android.intent.action.VIEW "''${1:-https://db.ltvnt.com}"
      ''} %u";
      icon = "web-browser";
      categories = [ "Network" "WebBrowser" ];
      mimeTypes = [ "x-scheme-handler/http" "x-scheme-handler/https" ];
    })
  ];
  xdg.mime.defaultApplications = {
    "x-scheme-handler/http" = "waydroid-firefox-browser.desktop";
    "x-scheme-handler/https" = "waydroid-firefox-browser.desktop";
  };

  # Remove the overlay left by the former experimental loopback camera.
  systemd.services.waydroid-container.preStart = lib.mkBefore ''
    overlay=/var/lib/waydroid/overlay/vendor/etc/external_camera_config.xml
    if cmp -s "$overlay" ${pkgs.writeText "external_camera_config.xml" ''
      <ExternalCamera>
        <Provider>
          <ignore>
            ${lib.concatMapStringsSep "\n" (id: "<id>${toString id}</id>") (lib.range 0 13)}
          </ignore>
        </Provider>
        <Device>
          <Orientation degree="90"/>
        </Device>
      </ExternalCamera>
    ''}; then
      rm "$overlay"
    fi
  '';
}
