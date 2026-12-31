{ config, inputs, lib, pkgs, ... }:

let
  kernel = config.mobile.boot.stage-1.kernel.pkgs.callPackage
    "${inputs.mobile-nixos}/devices/families/sdm845-mainline/kernel" { };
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
}
