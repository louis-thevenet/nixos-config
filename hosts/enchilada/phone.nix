{ ... }:

{
  imports = [
    ./kernel.nix
    ./battery.nix
    ./camera.nix
    ./modem.nix
    ./phosh-settings.nix
    ./power.nix
  ];

  programs.feedbackd.enable = true;
}
