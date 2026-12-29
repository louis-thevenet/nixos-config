{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.waydroid;
  network = "/run/waydroid-lxc/network_up";
  install = name: app: ''
    install_apk ${lib.escapeShellArg name} ${toString app.versionCode} ${lib.escapeShellArg (toString app.apk)}
  '';
in
{
  options.mobile.waydroid.apps = lib.mkOption {
    default = { };
    description = "Single APKs to install on Android startup, keyed by Android package name.";
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        apk = lib.mkOption { type = lib.types.package; };
        versionCode = lib.mkOption { type = lib.types.ints.positive; };
      };
    });
  };

  config = lib.mkIf (cfg.enable && cfg.apps != { }) {
    # Waydroid 1.6.3 creates this file before starting LXC and removes it
    # on shutdown. PathChanged avoids continuously retriggering a oneshot.
    systemd.paths.waydroid-apps = {
      wantedBy = [ "multi-user.target" ];
      pathConfig.PathChanged = network;
    };

    systemd.services.waydroid-apps = {
      description = "Install declared Waydroid applications";
      wantedBy = [ "multi-user.target" ];
      after = [ "waydroid-container.service" ];
      unitConfig.ConditionPathExists = network;
      serviceConfig = {
        Type = "oneshot";
        TimeoutStartSec = "5min";
      };
      path = [ pkgs.lxc ];
      script = ''
        android() {
          lxc-attach -P /var/lib/waydroid/lxc -n waydroid --clear-env \
            --set-var ANDROID_ROOT=/system --set-var ANDROID_DATA=/data \
            --set-var PATH=/system/bin -- "$@"
        }

        version() {
          android /system/bin/cmd package list packages --show-versioncode --user 0 "$1" |
            while read -r package code; do
              if [ "$package" = "package:$1" ]; then
                echo "''${code#versionCode:}"
              fi
            done
        }

        install_apk() {
          local current size
          current=$(version "$1")
          if [ -n "$current" ] && [ "$current" -ge "$2" ]; then
            return
          fi
          echo "Installing $1 (version code $2)"
          size=$(stat -Lc %s "$3")
          android /system/bin/cmd package install --user 0 -r -S "$size" - < "$3"
          test "$(version "$1")" = "$2"
        }

        set -o pipefail
        until [ "$(android /system/bin/getprop sys.boot_completed 2>/dev/null)" = 1 ]; do
          test -e ${network} || exit 0
          sleep 3
        done
        ${lib.concatStrings (lib.mapAttrsToList install cfg.apps)}
      '';
    };
  };
}
