{ ... }:

{
  imports = [
    ./kernel.nix
    ./battery.nix
    ./camera.nix
    ./modem.nix
    ./phosh-settings.nix
  ];

  programs.feedbackd.enable = true;

}
