{ config, lib, pkgs, ... }:

{
  programs.dconf.profiles.user.databases = [
    {
      settings."org/gnome/desktop/session".idle-delay = lib.gvariant.mkUint32 30;
      settings."org/gnome/settings-daemon/plugins/power" = {
        sleep-inactive-ac-type = "nothing";
        sleep-inactive-battery-timeout = lib.gvariant.mkInt32 60;
      };
    }
  ];

  # The SDM845 Wi-Fi driver supports packet patterns, but not the "any" trigger.
  networking.networkmanager.settings.connection."wifi.wake-on-wlan" = 8;
  networking.networkmanager.dispatcherScripts = [
    {
      source = pkgs.writeShellScript "wifi-packet-wakeup" ''
        if [ "$1" = wlan0 ] && [ "$2" = up ]; then
          # Keep the magic packet trigger: NetworkManager does not recognize
          # pattern-only WoWLAN when deciding whether to disconnect for sleep.
          # Match TCP source ports 5228-5230 (FCM), with fixed IP headers.
          ${pkgs.iw}/bin/iw phy phy0 wowlan enable magic-packet patterns \
            12+08:00:45:-:-:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:14:6c \
            12+08:00:45:-:-:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:14:6d \
            12+08:00:45:-:-:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:14:6e \
            12+86:dd:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:14:6c \
            12+86:dd:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:14:6d \
            12+86:dd:-:-:-:-:-:-:06:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:-:14:6e
        fi
      '';
    }
  ];
  environment.systemPackages = [ pkgs.iw ];

  services.udev.extraRules = ''
    # SDM845 modem QRTR wake source (calls, SMS and modem events).
    ACTION=="add|change", SUBSYSTEM=="rpmsg", KERNEL=="4080000.remoteproc:glink-edge.IPCRTR.-1.-1", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
    ACTION=="add|change", SUBSYSTEM=="platform", KERNEL=="18800000.wifi", TEST=="power/wakeup", ATTR{power/wakeup}="enabled"
    SUBSYSTEM=="input", KERNEL=="event*", ENV{GM_WAKEUP_KEY_114}="0", ENV{GM_WAKEUP_KEY_115}="0"
  '';

  # Also cover devices already present when switching configurations.
  systemd.tmpfiles.rules = [
    "w- /sys/bus/platform/devices/18800000.wifi/power/wakeup - - - - enabled"
    "w- /sys/bus/rpmsg/devices/4080000.remoteproc:glink-edge.IPCRTR.-1.-1/power/wakeup - - - - enabled"
  ];

  systemd.services.ModemManager.serviceConfig.ExecStart = [
    ""
    "${config.networking.modemmanager.package}/sbin/ModemManager --test-quick-suspend-resume"
  ];
  systemd.services.iio-sensor-proxy.serviceConfig.TimeoutStopSec = 3;
}
