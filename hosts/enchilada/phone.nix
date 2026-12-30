{ config, pkgs, ... }:

{
  programs.calls.enable = true;
  programs.feedbackd.enable = true;

  # Restore the tested RED by SFR IMS setup after the SIM is unlocked.
  mobile.quirks.qualcomm.sdm845-modem.volte = {
    enable = true;
    operatorCode = "20810";
    # ROW_Commercial, from this phone's installed modem profiles.
    profileId = "E2:A7:28:7E:88:0D:DE:E8:97:5D:5F:1E:7A:47:C2:4A:02:72:22:C2";
  };

  # Mobile NixOS tags the camera heap in 99-local.rules, after logind's
  # 73-seat-late.rules has already checked for uaccess.
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "enchilada-camera-access";
      destination = "/etc/udev/rules.d/70-enchilada-camera.rules";
      text = ''
        SUBSYSTEM=="dma_heap", KERNEL=="reserved", TAG+="uaccess"
      '';
    })
  ];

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
