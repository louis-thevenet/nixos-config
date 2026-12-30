{ pkgs, ... }:

{
  programs.calls.enable = true;
  programs.feedbackd.enable = true;

  # Uses the system Phosh build and its device-specific dependencies.
  environment.systemPackages = [ pkgs.phosh-mobile-settings ];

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
}
