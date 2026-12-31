{ config, inputs, lib, pkgs, ... }:

let
  kernel = config.mobile.boot.stage-1.kernel.pkgs.callPackage
    "${inputs.mobile-nixos}/devices/families/sdm845-mainline/kernel" { };
  resetBatteryGauge = pkgs.writeShellApplication {
    name = "reset-battery-gauge";
    runtimeInputs = [ pkgs.i2c-tools pkgs.kmod pkgs.util-linux ];
    text = builtins.readFile ./reset-battery-gauge.sh;
  };
in
{
  # Upstream fixes for the factory calibration and charger notifications.
  mobile.boot.stage-1.kernel.package = lib.mkForce (kernel.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (pkgs.fetchurl {
        name = "oneplus-align-battery-design-values-with-bq27411-otp.patch";
        url = "https://raw.githubusercontent.com/lore-kernel-org-archives/phone-devel.0/11b7eaa17a342e4fa1c6985a79ecb9906ee5b51d/m";
        hash = "sha256-ZkpLNaRXp1ZDR+XxEo+jZoAM+hZocorO9Sc2rG9e2eo=";
      })
      (pkgs.fetchurl {
        name = "oneplus-link-fuel-gauge-to-charger.patch";
        url = "https://github.com/torvalds/linux/commit/a662544ec8fa4f40f98d1702a5b2443c1bb37ac2.patch";
        hash = "sha256-otSGR00KOsjr4fnU5WDW6tphbjm1UeqsUZ9ig/4rj1M=";
      })
    ];
  }));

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
