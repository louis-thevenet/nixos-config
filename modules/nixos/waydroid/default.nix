{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.waydroid;
  package = config.virtualisation.waydroid.package;
  images = pkgs.callPackage ./images.nix { };
  systemImage = images.${cfg.systemType};
  yv12Overlay = pkgs.callPackage ./yv12-gralloc.nix { inherit systemImage; vendorImage = images.vendor; };
  yv12MapperOverlay = pkgs.callPackage ./yv12-mapper.nix { vendorImage = images.vendor; };
  vendorOverlay = pkgs.runCommand "waydroid-vendor-overlay" { } (''
    mkdir -p "$out"
  '' + lib.optionalString cfg.fixYv12Import ''
    cp -a ${yv12Overlay}/. "$out/"
    chmod -R u+w "$out"
  '' + lib.optionalString (cfg.externalCameraConfig != null) ''
    install -Dm644 ${cfg.externalCameraConfig} "$out/etc/external_camera_config.xml"
  '' + lib.optionalString (cfg.externalCameraConfig != null && cfg.fixYv12Import) ''
    cp -a ${yv12MapperOverlay}/. "$out/"
  '');
  propertiesFile = pkgs.writeText "waydroid-nixos-properties.json" (builtins.toJSON cfg.properties);
  generation = pkgs.writeText "waydroid-generation" ''
    ${package}
    ${systemImage}
    ${images.vendor}
  '';
in
{
  imports = [ ./apps.nix ./firewall.nix ./ringer.nix ];

  options.mobile.waydroid.enable = lib.mkEnableOption "Waydroid with pinned ARM64 LineageOS images";

  options.mobile.waydroid.systemType = lib.mkOption {
    type = lib.types.enum [ "VANILLA" "GAPPS" ];
    default = "VANILLA";
    description = "Android system image. GAPPS includes Google Play services.";
  };

  options.mobile.waydroid.properties = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description = "Android boot properties overridden by NixOS at each Waydroid session start.";
  };

  options.mobile.waydroid.fixYv12Import = lib.mkEnableOption "repair YV12 buffer metadata for the pinned ARM64 minigbm HAL";

  options.mobile.waydroid.externalCameraConfig = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = "Configuration XML for Android’s external camera provider.";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isAarch64;
        message = "The pinned Waydroid images require an ARM64 host.";
      }
    ];

    virtualisation.waydroid.enable = true;
    virtualisation.waydroid.package = lib.mkIf (cfg.properties != { } || cfg.fixYv12Import || cfg.externalCameraConfig != null) (
      (if config.networking.nftables.enable then pkgs.waydroid-nftables else pkgs.waydroid).overrideAttrs (old: {
        # Merge declarative properties when generating the session's property file,
        # so changing or removing an override needs no edits to waydroid.cfg.
        patches = (old.patches or [ ]) ++ [
          (pkgs.writeText "waydroid-nixos-properties.patch" ''
            --- a/tools/helpers/images.py
            +++ b/tools/helpers/images.py
            @@ -157,4 +157,10 @@
            +    if os.path.isfile("/etc/waydroid-extra/nixos-properties.json"):
            +        with open("/etc/waydroid-extra/nixos-properties.json") as f:
            +            overrides = json.load(f)
            +        props = [prop for prop in props if prop.partition("=")[0] not in overrides]
            +        props.extend(key + "=" + value for key, value in overrides.items())
            +
                 with open(full_props_path, "w") as f:
                     for prop in props:
                         f.write(prop + "\n")
                 os.chmod(full_props_path, 0o644)
          '')
          # Device nodes can appear after Waydroid initialization (e.g. cameras).
          (pkgs.writeText "waydroid-refresh-device-nodes.patch" ''
            --- a/tools/helpers/lxc.py
            +++ b/tools/helpers/lxc.py
            @@ -400,3 +400,10 @@
             def start(args):
            +    args.vendor_type = tools.config.load(args)["waydroid"]["vendor_type"]
            +    nodes = generate_nodes_lxc_config(args)
            +    lxc_path = tools.config.defaults["lxc"] + "/waydroid"
            +    config_nodes_tmp_path = args.work + "/config_nodes"
            +    with open(config_nodes_tmp_path, "w") as f:
            +        f.writelines(node + "\n" for node in nodes)
            +    os.replace(config_nodes_tmp_path, lxc_path + "/config_nodes")
                 command = ["lxc-start", "-P", tools.config.defaults["lxc"],
                            "-F", "-n", "waydroid", "--", "/init"]
          '')
          (pkgs.writeText "waydroid-nixos-vendor-overlay.patch" ''
            --- a/tools/helpers/images.py
            +++ b/tools/helpers/images.py
            @@ -180,4 +180,6 @@
                 if cfg["waydroid"]["mount_overlays"] == "True":
            -        helpers.mount.mount_overlay(args, [tools.config.defaults["overlay"] + "/vendor",
            +        nixos_overlay = "/etc/waydroid-extra/nixos-vendor-overlay"
            +        lower_dirs = [nixos_overlay] if os.path.isdir(nixos_overlay) else []
            +        helpers.mount.mount_overlay(args, lower_dirs + [tools.config.defaults["overlay"] + "/vendor",
                                                        tools.config.defaults["rootfs"] + "/vendor"],
                                                 tools.config.defaults["rootfs"] + "/vendor",
          '')
        ];
      })
    );

    # This upstream preinstalled-image location disables Waydroid's OTA fetches.
    environment.etc = {
      "waydroid-extra/images/system.img".source = systemImage;
      "waydroid-extra/images/vendor.img".source = images.vendor;
      "waydroid-extra/nixos-properties.json".source = propertiesFile;
      "waydroid-extra/nixos-vendor-overlay" = lib.mkIf (cfg.fixYv12Import || cfg.externalCameraConfig != null) { source = vendorOverlay; };
    };

    # Only the D-Bus service starts at boot. Android starts on user demand.
    # Updating either image changes ExecStartPre and restarts the service.
    systemd.services.waydroid-container = {
      path = [ pkgs.diffutils pkgs.gnugrep ];
      restartTriggers = [ propertiesFile ] ++ lib.optional (cfg.fixYv12Import || cfg.externalCameraConfig != null) vendorOverlay;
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
