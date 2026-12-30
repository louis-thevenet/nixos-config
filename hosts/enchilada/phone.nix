{ config, inputs, lib, pkgs, ... }:

let
  gst = pkgs.gst_all_1;
  kernel = config.mobile.boot.stage-1.kernel.pkgs.callPackage
    "${inputs.mobile-nixos}/devices/families/sdm845-mainline/kernel" { };
  loopbackSource = pkgs.fetchFromGitHub {
    owner = "umlaeute";
    repo = "v4l2loopback";
    tag = "v0.15.4";
    hash = "sha256-+9wJIeEUP6iaGnfKPl06OuPW5oZdQyHuNDN/1SeHw5s=";
  };
in
{
  # Mobile NixOS does not export a kernel development output for external modules.
  # Build the loopback driver together with the device's existing kernel modules.
  mobile.boot.stage-1.kernel.package = lib.mkForce (kernel.overrideAttrs (old: {
    postPatch = old.postPatch + ''
      cp ${loopbackSource}/v4l2loopback{.c,.h,_formats.h} drivers/media/v4l2-core/
      chmod u+w drivers/media/v4l2-core/v4l2loopback_formats.h
      # Android's external camera HAL rejects MJPEG buffers above 2 bytes/pixel.
      sed -i '/"Motion-JPEG"/,/FORMAT_FLAGS_COMPRESSED/s/\.depth = 32/\.depth = 16/' drivers/media/v4l2-core/v4l2loopback_formats.h
      grep -A 3 '"Motion-JPEG"' drivers/media/v4l2-core/v4l2loopback_formats.h | grep -q '\.depth = 16'
      echo 'obj-m += v4l2loopback.o' >> drivers/media/v4l2-core/Makefile
    '';
  }));
  boot.kernelModules = [ "v4l2loopback" ];
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=1 video_nr=20 card_label="Waydroid Camera" exclusive_caps=1 max_buffers=4
  '';

  # Exclude the raw CAMSS and codec nodes from Android camera enumeration.
  systemd.services.waydroid-container.preStart = lib.mkBefore ''
    install -d /var/lib/waydroid/overlay/vendor/etc
    install -m 644 ${pkgs.writeText "external_camera_config.xml" ''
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
    ''} /var/lib/waydroid/overlay/vendor/etc/external_camera_config.xml
  '';

  programs.calls.enable = true;
  programs.feedbackd.enable = true;

  # Uses the system Phosh build and its device-specific dependencies.
  environment.systemPackages = [
    pkgs.phosh-mobile-settings
    (pkgs.writeShellApplication {
      name = "waydroid-camera";
      runtimeInputs = [ gst.gstreamer pkgs.ffmpeg-headless ];
      runtimeEnv.GST_PLUGIN_SYSTEM_PATH_1_0 = lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" [
        gst.gstreamer
        gst.gst-plugins-base
        gst.gst-plugins-good
        pkgs.libcamera
      ];
      text = ''
        case "''${1:-back}" in
          back) camera=/base/soc@0/cci@ac4a000/i2c-bus@0/camera@1a ;;
          front) camera=/base/soc@0/cci@ac4a000/i2c-bus@0/camera@10 ;;
          *) echo "Usage: waydroid-camera [back|front]" >&2; exit 1 ;;
        esac
        gst-launch-1.0 -q libcamerasrc camera-name="$camera" \
          ! video/x-raw,width=1280,height=720,framerate=30/1 \
          ! videoconvert ! video/x-raw,format=I420 ! jpegenc ! fdsink \
          | ffmpeg -hide_banner -loglevel warning -f mjpeg -framerate 30 -i - -c:v copy -f v4l2 /dev/video20
      '';
    })
    (pkgs.writeShellApplication {
      name = "reset-battery-gauge";
      runtimeInputs = [ pkgs.i2c-tools pkgs.kmod ];
      text = ''
        if [[ $EUID -ne 0 ]]; then
          echo "Run with sudo: sudo reset-battery-gauge" >&2
          exit 1
        fi

        modprobe i2c-dev
        driver=/sys/bus/i2c/drivers/bq27xxx-battery
        device=10-0055
        echo "$device" > "$driver/unbind"
        trap 'echo "$device" > "$driver/bind"' EXIT

        # Unseal the BQ27411 and restore its volatile configuration from ROM.
        i2cset -y 10 0x55 0x00 0x8000 w
        i2cset -y 10 0x55 0x00 0x8000 w
        i2cset -y 10 0x55 0x00 0x0041 w
        sleep 3
      '';
    })
  ];

  # Restore the tested RED by SFR IMS setup after the SIM is unlocked.
  mobile.quirks.qualcomm.sdm845-modem.volte = {
    enable = true;
    operatorCode = "20810";
    # ROW_Commercial, from this phone's installed modem profiles.
    profileId = "E2:A7:28:7E:88:0D:DE:E8:97:5D:5F:1E:7A:47:C2:4A:02:72:22:C2";
  };

  # Mobile NixOS tags the camera heap in 99-local.rules, after logind's
  # 73-seat-late.rules has already checked for uaccess.
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "enchilada-camera-access";
      destination = "/etc/udev/rules.d/70-enchilada-camera.rules";
      text = ''
        SUBSYSTEM=="dma_heap", KERNEL=="reserved", TAG+="uaccess"
        SUBSYSTEM=="video4linux", KERNEL=="video20", MODE="0666"
      '';
    })
  ];
}
