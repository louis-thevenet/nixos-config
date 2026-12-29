{ config, pkgs, ... }:

{
  programs.calls.enable = true;
  programs.feedbackd.enable = true;

  environment.systemPackages = with pkgs; [
    chatty
    phosh-mobile-settings
    snapshot
  ];

  # Chatty uses the deprecated libolm library for Matrix, even for an
  # installation used only for SMS. Keep the exception local to the phone.
  nixpkgs.config.permittedInsecurePackages = [ "olm-3.2.16" ];

  systemd.packages = [
    pkgs.calls
    pkgs.chatty
    config.programs.feedbackd.package
  ];

  systemd.user.services = {
    calls-daemon.wantedBy = [ "gnome-session.target" ];
    "sm.puri.Chatty-daemon".wantedBy = [ "gnome-session.target" ];

    # The kernel exposes the three-position slider as ABS_SND_PROFILE.
    # Feedbackd already maps these events to silent, vibrate and ring.
    fbd-alert-slider.wantedBy = [ "graphical-session.target" ];
  };
}
