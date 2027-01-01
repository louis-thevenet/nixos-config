{ config, ... }:

{
  programs.dconf.profiles.user.databases = [
    {
      settings."org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type = "nothing";
    }
  ];

  services.udev.extraRules = ''
    SUBSYSTEM=="input", KERNEL=="event*", ENV{GM_WAKEUP_KEY_114}="0", ENV{GM_WAKEUP_KEY_115}="0"
  '';

  systemd.services.ModemManager.serviceConfig.ExecStart = [
    ""
    "${config.networking.modemmanager.package}/sbin/ModemManager --test-quick-suspend-resume"
  ];
  systemd.services.iio-sensor-proxy.serviceConfig.TimeoutStopSec = 3;
}
