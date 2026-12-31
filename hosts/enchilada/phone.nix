{ pkgs, ... }:

{
  imports = [
    ./kernel.nix
    ./battery.nix
    ./camera.nix
    ./modem.nix
  ];

  programs.feedbackd.enable = true;

  # Uses the system Phosh build and its device-specific dependencies.
  environment.systemPackages = [ pkgs.phosh-mobile-settings ];
}
