{ config, pkgs, ... }:

{
  programs.dconf.profiles.user.databases = [
    {
      settings."org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type = "nothing";
    }
  ];

  # Experimental: wake on incoming Wi-Fi activity, not just magic packets.
  # NetworkManager applies this to profiles using the default WoWLAN setting.
  networking.networkmanager.settings.connection."wifi.wake-on-wlan" = 2;
  environment.systemPackages = [ pkgs.iw ];

  services.udev.extraRules = ''
    # SDM845 modem QRTR wake source (calls, SMS and modem events).
    ACTION=="add|change", SUBSYSTEM=="rpmsg", KERNEL=="4080000.remoteproc:glink-edge.IPCRTR.-1.-1", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
    SUBSYSTEM=="input", KERNEL=="event*", ENV{GM_WAKEUP_KEY_114}="0", ENV{GM_WAKEUP_KEY_115}="0"
  '';

  # Also cover devices already present when switching configurations.
  systemd.tmpfiles.rules = [
    "w- /sys/bus/rpmsg/devices/4080000.remoteproc:glink-edge.IPCRTR.-1.-1/power/wakeup - - - - enabled"
  ];

  systemd.services.ModemManager.serviceConfig.ExecStart = [
    ""
    "${config.networking.modemmanager.package}/sbin/ModemManager --test-quick-suspend-resume"
  ];
  systemd.services.iio-sensor-proxy.serviceConfig.TimeoutStopSec = 3;
}
