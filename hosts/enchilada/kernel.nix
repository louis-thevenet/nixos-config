{ config, inputs, lib, pkgs, ... }:

let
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
  # Upstream fixes for the factory calibration and charger notifications.
  mobile.boot.stage-1.kernel.package = lib.mkForce (kernel.overrideAttrs (old: {
    # Build with the mobile kernel, which does not expose a development output.
    postPatch = old.postPatch + ''
      cp ${loopbackSource}/v4l2loopback{.c,.h,_formats.h} drivers/media/v4l2-core/
      chmod u+w drivers/media/v4l2-core/v4l2loopback_formats.h
      # Android's external HAL limits MJPEG buffers to two bytes per pixel.
      sed -i '/"Motion-JPEG"/,/FORMAT_FLAGS_COMPRESSED/s/\.depth = 32/\.depth = 16/' drivers/media/v4l2-core/v4l2loopback_formats.h
      grep -A 3 '"Motion-JPEG"' drivers/media/v4l2-core/v4l2loopback_formats.h | grep -q '\.depth = 16'
      echo 'obj-m += v4l2loopback.o' >> drivers/media/v4l2-core/Makefile
    '';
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
