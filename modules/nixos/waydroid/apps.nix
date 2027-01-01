{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.waydroid;
  downloader = pkgs.callPackage ./goopdl.nix { };
  network = "/run/waydroid-lxc/network_up";
  install = name: app: ''
    run_install install_apk ${lib.escapeShellArg name} ${toString app.versionCode} ${lib.escapeShellArg (toString app.apk)}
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

  options.mobile.waydroid.playStoreApps = lib.mkOption {
    type = lib.types.listOf (lib.types.strMatching "[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+");
    default = [ ];
    description = "Google Play package IDs to download and install if missing.";
  };

  options.mobile.waydroid.componentStates = lib.mkOption {
    type = lib.types.attrsOf (lib.types.enum [ "default" "enabled" "disabled" ]);
    default = { };
    description = "Android component states for user 0, keyed by package/component. Set a component to default to restore its manifest-defined state.";
  };

  options.mobile.waydroid.autofillService = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Android autofill service component to select for user 0 after app installation.";
  };

  options.mobile.waydroid.defaultBrowser = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Android browser package to select for user 0 after app installation.";
  };

  options.mobile.waydroid.inputMethod = lib.mkOption {
    type = lib.types.nullOr (lib.types.submodule {
      options = {
        id = lib.mkOption { type = lib.types.str; };
        subtypeId = lib.mkOption { type = lib.types.int; };
      };
    });
    default = null;
    description = "Android input method and keyboard subtype selected for user 0.";
  };

  config = lib.mkIf (cfg.enable && (
    cfg.apps != { } || cfg.playStoreApps != [ ] || cfg.autofillService != null || cfg.inputMethod != null || cfg.defaultBrowser != null || cfg.componentStates != { }
  )) {
    users.groups.waydroid-download = lib.mkIf (cfg.playStoreApps != [ ]) { };
    users.users.waydroid-download = lib.mkIf (cfg.playStoreApps != [ ]) {
      isSystemUser = true;
      group = "waydroid-download";
      home = "/var/lib/waydroid-download";
      createHome = true;
    };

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
        Type = "exec";
        RuntimeMaxSec = "15min";
      };
      path = [ pkgs.lxc ] ++ lib.optionals (cfg.playStoreApps != [ ]) [ pkgs.util-linux ];
      script = ''
        android() {
          lxc-attach -l ERROR -P /var/lib/waydroid/lxc -n waydroid --clear-env \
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

        wait_running() {
          until [ "$(lxc-info -P /var/lib/waydroid/lxc -n waydroid -sH)" = RUNNING ]; do
            test -e ${network} || return 1
            sleep 3
          done
        }

        # Stage files in the running container's filesystem. Passing a host
        # file descriptor to Android's package manager can fail over Binder.
        stage_apks() {
          local pid
          wait_running
          pid=$(lxc-info -P /var/lib/waydroid/lxc -n waydroid -pH)
          [[ "$pid" =~ ^[0-9]+$ ]]
          stage=$(mktemp -d "/proc/$pid/root/data/local/tmp/nixos-apks.XXXXXXXX")
          android_stage="/data/local/tmp/$(basename "$stage")"
          chmod 755 "$stage"
        }

        install_apk() (
          local current stage android_stage
          current=$(version "$1")
          if [ -n "$current" ] && [ "$current" -ge "$2" ]; then
            exit 0
          fi
          echo "Installing $1 (version code $2)"
          stage_apks
          trap 'rm -rf "$stage"' EXIT
          install -m 644 "$3" "$stage/base.apk"
          android /system/bin/cmd package install --user 0 -r "$android_stage/base.apk"
          test "$(version "$1")" = "$2"
        )

        ${lib.optionalString (cfg.playStoreApps != [ ]) ''
          install_play_app() (
            set -e
            local name="$1" directory result session apk size
            if [ -n "$(version "$name")" ]; then
              exit 0
            fi
            directory=$(mktemp -d)
            trap 'rm -rf "$directory"' EXIT
            chown waydroid-download:waydroid-download "$directory"
            runuser -u waydroid-download -- ${downloader}/bin/goopdl download "$name" \
              --arch arm64 --profile HE --splits --integrity-manifest "$directory/manifest.json" -o "$directory"
            local stage android_stage
            stage_apks
            trap 'rm -rf "$stage" "$directory"' EXIT
            shopt -s nullglob
            local -a apks=("$directory"/*.apk)
            test "''${#apks[@]}" -gt 0
            # -p selects inherit-existing mode, which requires an installed base.
            result=$(android /system/bin/cmd package install-create --user 0 -r --pkg "$name")
            session=$(echo "$result" | sed -n 's/^Success: created install session \[\([0-9]*\)\]$/\1/p')
            test -n "$session"
            trap 'android /system/bin/cmd package install-abandon "$session" || true; rm -rf "$stage" "$directory"' EXIT
            for apk in "''${apks[@]}"; do
              local filename
              filename=$(basename "$apk")
              runuser -u waydroid-download -- cat "$apk" > "$stage/$filename"
              chmod 644 "$stage/$filename"
              size=$(stat -Lc %s "$stage/$filename")
              android /system/bin/cmd package install-write -S "$size" "$session" "$filename" "$android_stage/$filename"
            done
            # A commit consumes the session, even on failure.
            trap 'rm -rf "$stage" "$directory"' EXIT
            echo "Committing installation of $name"
            android /system/bin/cmd package install-commit "$session"
            test -n "$(version "$name")"
            echo "Installed $name"
          )
        ''}

        set -o pipefail
        wait_running || exit 0
        until [ "$(android /system/bin/getprop sys.boot_completed 2>/dev/null)" = 1 ]; do
          test -e ${network} || exit 0
          # Some phone bootloaders expose charger mode in the host cmdline.
          # Android init can inherit it and wait indefinitely for a full boot.
          if [ "$(android /system/bin/getprop ro.bootmode 2>/dev/null)" = charger ] &&
             [ "$(android /system/bin/getprop sys.boot_from_charger_mode 2>/dev/null)" != 1 ]; then
            android /system/bin/setprop sys.boot_from_charger_mode 1 || true
          fi
          sleep 3
        done
        failed=0
        run_install() {
          "$@" &
          if ! wait "$!"; then
            echo "Installation failed for $2" >&2
            failed=1
          fi
        }
        ${lib.concatStrings (lib.mapAttrsToList install cfg.apps)}
        ${lib.concatMapStringsSep "\n" (name: "run_install install_play_app ${lib.escapeShellArg name}") cfg.playStoreApps}
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (component: state: ''
          if ! android /system/bin/cmd package ${
            { default = "default-state"; enabled = "enable"; disabled = "disable"; }.${state}
          } --user 0 ${lib.escapeShellArg component}; then
            printf 'Failed to set Android component state for %s\n' ${lib.escapeShellArg component} >&2
            failed=1
          fi
        '') cfg.componentStates)}
        ${lib.optionalString (cfg.defaultBrowser != null) ''
          browser=${lib.escapeShellArg cfg.defaultBrowser}
          if [ -n "$(version "$browser")" ]; then
            android /system/bin/cmd role add-role-holder --user 0 android.app.role.BROWSER "$browser"
          else
            echo "Android browser is not installed" >&2
            failed=1
          fi
        ''}
        ${lib.optionalString (cfg.autofillService != null) ''
          autofill=${lib.escapeShellArg cfg.autofillService}
          if [ -n "$(version "''${autofill%%/*}")" ]; then
            android /system/bin/settings --user 0 put secure autofill_service "$autofill"
            echo "Selected Android autofill service $autofill"
          else
            echo "Autofill provider is not installed" >&2
            failed=1
          fi
        ''}
        ${lib.optionalString (cfg.inputMethod != null) ''
          ime=${lib.escapeShellArg cfg.inputMethod.id}
          subtype=${toString cfg.inputMethod.subtypeId}
          enabled=$(android /system/bin/settings --user 0 get secure enabled_input_methods)
          IFS=: read -r -a methods <<< "$enabled"
          selected="$ime;$subtype"
          # Preserve any other enabled input methods, including voice typing.
          for method in "''${methods[@]}"; do
            if [ -n "$method" ] && [ "$method" != null ] && [ "''${method%%;*}" != "$ime" ]; then
              selected="$selected:$method"
            fi
          done
          if [ "$enabled" != "$selected" ]; then
            android /system/bin/settings --user 0 put secure enabled_input_methods "$selected"
          fi
          if [ "$(android /system/bin/settings --user 0 get secure default_input_method)" != "$ime" ]; then
            android /system/bin/ime set --user 0 "$ime"
          fi
          if [ "$(android /system/bin/settings --user 0 get secure selected_input_method_subtype)" != "$subtype" ]; then
            android /system/bin/settings --user 0 put secure selected_input_method_subtype "$subtype"
          fi
        ''}
        exit "$failed"
      '';
    };
  };
}
