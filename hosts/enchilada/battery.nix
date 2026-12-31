{ lib, pkgs, ... }:

let
  resetBatteryGauge = pkgs.writeShellApplication {
    name = "reset-battery-gauge";
    runtimeInputs = [ pkgs.i2c-tools pkgs.kmod pkgs.util-linux ];
    text = builtins.readFile ./reset-battery-gauge.sh;
  };
in
{
  # Check before UPower starts, then while awake. Its critical-action timeout
  # is 20 seconds, leaving time for a confirmed reset and reprobe.
  systemd.services.battery-gauge-recovery = {
    description = "Recover implausibly low BQ27411 battery readings";
    wantedBy = [ "upower.service" ];
    before = [ "upower.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe resetBatteryGauge} --automatic";
      TimeoutStartSec = "15s";
    };
  };
  systemd.timers.battery-gauge-recovery = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5s";
      OnUnitInactiveSec = "5s";
      AccuracySec = "1s";
    };
  };

  environment.systemPackages = [ resetBatteryGauge ];
}
