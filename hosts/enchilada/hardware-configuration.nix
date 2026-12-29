{ inputs, ... }:

{
  imports = [
    (import "${inputs.mobile-nixos}/lib/configuration.nix" {
      device = "oneplus-enchilada";
    })
  ];

  networking.hostName = "enchilada";

  # Stage-1 strips the keyboard data and CLI features that these tests expect.
  nixpkgs.overlays = [
    (final: prev: {
      mobile-nixos = prev.mobile-nixos // {
        stage-1 =
          (final.appendOverlays [
            (import "${inputs.mobile-nixos}/boot/overlay")
            (_final: stage1: {
              libxkbcommon = stage1.libxkbcommon.overrideAttrs (old: {
                mesonCheckFlags = (old.mesonCheckFlags or [ ]) ++ [ "--no-suite=python-tests" ];
              });
            })
          ]).mobile-nixos.stage-1;
      };
    })
  ];
}
