{ pkgs, ... }:

{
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
