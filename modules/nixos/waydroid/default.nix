{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.waydroid;
  package = config.virtualisation.waydroid.package;
  images = pkgs.callPackage ./images.nix { };
  generation = pkgs.writeText "waydroid-generation" ''
    ${package}
    ${images.system}
    ${images.vendor}
  '';
in
{
  imports = [ ./firewall.nix ];

  options.mobile.waydroid.enable = lib.mkEnableOption "Waydroid with pinned ARM64 LineageOS images";

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isAarch64;
        message = "The pinned Waydroid images require an ARM64 host.";
      }
    ];

    virtualisation.waydroid.enable = true;

    # This upstream preinstalled-image location disables Waydroid's OTA fetches.
    environment.etc = {
      "waydroid-extra/images/system.img".source = images.system;
      "waydroid-extra/images/vendor.img".source = images.vendor;
    };

    # Only the D-Bus service starts at boot. Android starts on user demand.
    # Updating either image changes ExecStartPre and restarts the service.
    systemd.services.waydroid-container = {
      path = [ pkgs.diffutils pkgs.gnugrep ];
      preStart = ''
        state=/var/lib/waydroid
        images=/etc/waydroid-extra/images
        marker=$state/.nixos-generation
        test -s "$images/system.img"
        test -s "$images/vendor.img"

        if [ -f "$state/waydroid.cfg" ] && ! grep -Fxq "images_path = $images" "$state/waydroid.cfg"; then
          echo "Existing Waydroid installation uses different images. Refusing to replace it." >&2
          exit 1
        fi

        if [ ! -f "$state/waydroid.cfg" ] || [ ! -d "$state/rootfs" ]; then
          ${package}/bin/waydroid --details-to-stdout init
        elif ! cmp -s ${generation} "$marker" ||
             [ ! -s "$state/waydroid_base.prop" ] || [ ! -s "$state/lxc/waydroid/config" ]; then
          ${package}/bin/waydroid --details-to-stdout upgrade --offline
        else
          exit 0
        fi

        grep -Fxq "images_path = $images" "$state/waydroid.cfg"
        test -s "$state/waydroid_base.prop"
        test -s "$state/lxc/waydroid/config"
        cp ${generation} "$marker.tmp"
        mv -f "$marker.tmp" "$marker"
      '';
    };
  };
}
