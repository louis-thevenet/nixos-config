{ config, lib, pkgs, ... }:

{
  imports = [ ../../modules/nixos/waydroid ./waydroid-camera.nix ];

  mobile.waydroid = {
    enable = true;
    systemType = "GAPPS";
    # Keep Android running for background push notifications while the host is awake.
    properties."persist.waydroid.suspend" = "false";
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
      "com.openai.chatgpt"
      "com.amazon.mShop.android.shopping"
      "fr.leboncoin"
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
  # Android sees a permanent Ethernet connection even when the host loses Wi-Fi.
  # Refresh its link after the host reconnects so background push clients reconnect.
  networking.networkmanager.dispatcherScripts = [
    {
      source = pkgs.writeShellScript "waydroid-network-reconnect" ''
        if [ "$2" != up ] || { [ "$1" != wlan0 ] && [ "$1" != qrtr0 ] && [ "$1" != rmnet_ipa0 ]; }; then
          exit 0
        fi
        if [ "$(${pkgs.lxc}/bin/lxc-info -P /var/lib/waydroid/lxc -n waydroid -sH 2>/dev/null)" != RUNNING ]; then
          exit 0
        fi
        ${pkgs.coreutils}/bin/timeout 15 ${pkgs.lxc}/bin/lxc-attach -P /var/lib/waydroid/lxc -n waydroid --clear-env -- /system/bin/sh -c '
          /system/bin/ip link set eth0 down &&
          /system/bin/sleep 1 &&
          /system/bin/ip link set eth0 up
        '
      '';
    }
  ];

  # Start Android in the background when the Phosh session is ready.
  systemd.user.services.waydroid-session = {
    description = "Waydroid background session";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStartPre = [
        "${pkgs.glib}/bin/gdbus wait --session --timeout=60 org.freedesktop.Notifications"
        "${pkgs.networkmanager}/bin/nm-online --timeout=60"
      ];
      ExecStart = "${lib.getExe config.virtualisation.waydroid.package} session start";
      Restart = "on-failure";
      RestartSec = 5;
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
