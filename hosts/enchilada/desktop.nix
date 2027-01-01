{ lib, pkgs, ... }:

{
  services.desktopManager.phosh = {
    enable = true;
    group = "users";
  };

  services.displayManager.phrog = {
    enable = true;
    osk.package = pkgs.stevia;
  };
  # The Phosh session is launched by greetd after authentication.
  systemd.services.phosh.enable = false;

  services.xserver.xkb.layout = "fr";

  nixpkgs.overlays = [
    (final: prev: {
      stevia = prev.stevia.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          terminal=$(find . -name terminal.json)
          french=$(dirname "$terminal")/fr.json

          # Reuse the French letter rows while preserving terminal-specific keys.
          ${lib.getExe final.buildPackages.jq} --slurpfile french "$french" '
            .locale = "fr" |
            reduce range(0; 2) as $level (.;
              .levels[$level].rows[0] |= (.[0:1] + $french[0].levels[$level].rows[0]) |
              .levels[$level].rows[1] |= (.[0:1] + $french[0].levels[$level].rows[1] + .[-1:]) |
              .levels[$level].rows[2] = $french[0].levels[$level].rows[2]
            )
          ' "$terminal" > "$terminal.new"
          mv "$terminal.new" "$terminal"
        '';
      });
    })
  ];
}
