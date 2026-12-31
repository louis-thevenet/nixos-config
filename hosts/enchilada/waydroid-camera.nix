{ lib, pkgs, ... }:

let
  gst = pkgs.gst_all_1;
  relay = pkgs.v4l2-relayd.overrideAttrs (old: {
    version = "0.2.0";
    src = pkgs.fetchurl {
      url = "https://gitlab.com/vicamo/v4l2-relayd/-/archive/upstream/0.2.0/v4l2-relayd-upstream-0.2.0.tar.gz";
      hash = "sha256-DAY+3xjcxu3N70bmlRKM/CstYJZOqFOMfnmiRUMQxT0=";
    };
    patches = (old.patches or [ ]) ++ [
      (pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/madeitdisfar/v4l2-relayd/280ad3034d32c869165a82e104b8ba4d401be541/quick-restart-fixes.patch";
        hash = "sha256-TbW/xYygpOVNS/vFTIUeUcM4ecr9EcdAcubgjx0//dY=";
      })
    ];
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.autoconf-archive ];
    preConfigure = "";
    configureFlags = [ "--with-systemdsystemunitdir=no" "--with-systemdsystemgeneratordir=no" "--with-modulesloaddir=no" ];
    meta = old.meta // { platforms = lib.platforms.linux; };
  });
  cameras = {
    rear = { number = 20; sensor = "0/camera@1a"; };
    front = { number = 21; sensor = "0/camera@10"; rotate180 = true; };
    rear-secondary = { number = 22; sensor = "1/camera@10"; };
  };
  # Match the colorimetry advertised by the fixed MJPG loopback format.
  caps = "video/x-raw,format=I420,width=1280,height=720,framerate=30/1,colorimetry=2:4:7:1";
in
{
  boot.kernelModules = [ "v4l2loopback" ];
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=3 video_nr=20,21,22 card_label="Waydroid Rear,Waydroid Front,Waydroid Rear Secondary" exclusive_caps=0,0,0 max_buffers=4
  '';

  services.udev.extraRules = lib.concatMapStringsSep "\n" (camera:
    ''SUBSYSTEM=="video4linux", KERNEL=="video${toString camera.number}", TAG+="systemd"''
  ) (lib.attrValues cameras);

  mobile.waydroid.externalCameraConfig = pkgs.writeText "external_camera_config.xml" ''
    <ExternalCamera>
      <Provider>
        <ignore>
          ${lib.concatMapStringsSep "\n" (id: "<id>${toString id}</id>") (lib.range 0 13)}
        </ignore>
      </Provider>
      <Device>
        <Orientation degree="90"/>
        <!-- The GStreamer producer allocates two shared V4L2 buffers. -->
        <NumVideoBuffers count="2"/>
        <NumStillBuffers count="2"/>
        <FpsList>
          <Limit width="1280" height="720" fpsBound="30.0"/>
        </FpsList>
      </Device>
    </ExternalCamera>
  '';

  systemd.services = lib.mapAttrs' (name: camera:
    let
      device = "/dev/video${toString camera.number}";
      unit = "dev-video${toString camera.number}.device";
      sensor = "/base/soc@0/cci@ac4a000/i2c-bus@${camera.sensor}";
      # Android's external HAL uses a single orientation for all cameras.
      # Enchilada's front sensor is mounted 180 degrees from the rear sensors.
      input = "libcamerasrc camera-name=${sensor} ! video/x-raw,width=1280,height=720,framerate=30/1 ! videoconvert"
        + lib.optionalString (camera.rotate180 or false) " ! videoflip method=rotate-180";
      output = "appsrc name=appsrc caps=${caps} ! jpegenc ! image/jpeg,parsed=true ! v4l2sink name=v4l2sink device=${device} sync=false";
    in
    lib.nameValuePair "waydroid-camera-${name}" {
      description = "On-demand Waydroid ${name} camera";
      wantedBy = [ "waydroid-container.service" ];
      before = [ "waydroid-container.service" ];
      after = [ unit ];
      bindsTo = [ unit ];
      partOf = [ "waydroid-container.service" ];
      environment.GST_DEBUG = "V4L2_RELAYD:3";
      environment.XDG_CACHE_HOME = "/var/cache/waydroid-camera-${name}";
      environment.GST_PLUGIN_SYSTEM_PATH_1_0 = lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" [
        gst.gstreamer gst.gst-plugins-base gst.gst-plugins-good pkgs.libcamera
      ];
      serviceConfig = {
        DynamicUser = true;
        SupplementaryGroups = [ "video" "render" ];
        CacheDirectory = "waydroid-camera-${name}";
        ExecStart = "${lib.getExe relay} -i ${lib.escapeShellArg input} -o ${lib.escapeShellArg output} -s 'videotestsrc pattern=black num-buffers=2' -w 5000";
        Restart = "always";
        RestartSec = 2;
        TimeoutStartSec = 15;
      };
      # GStreamer maps both JPEG and MJPG to image/jpeg. Lock the loopback
      # format to MJPG before opening the producer. Both capture and output
      # capabilities must be advertised for the producer to open a locked node.
      preStart = ''
        ${pkgs.v4l-utils}/bin/v4l2-ctl -d ${device} -c keep_format=0
        ${pkgs.v4l-utils}/bin/v4l2-ctl -d ${device} --set-fmt-video-out=width=1280,height=720,pixelformat=MJPG
        ${pkgs.v4l-utils}/bin/v4l2-ctl -d ${device} -c keep_format=1
      '';
      # Wait for the producer to allocate its streaming buffers.
      postStart = ''
        for attempt in $(seq 1 50); do
          if test "$(cat /sys/class/video4linux/video${toString camera.number}/buffers)" -gt 0 &&
             ${pkgs.v4l-utils}/bin/v4l2-ctl -d ${device} --get-fmt-video 2>/dev/null | grep -q "'MJPG'"; then
            exit 0
          fi
          sleep 0.2
        done
        exit 1
      '';
    }
  ) cameras;
}
