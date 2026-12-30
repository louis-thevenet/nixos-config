{ pkgs, ... }:

{
  programs.calls.enable = true;
  programs.feedbackd.enable = true;

  # Uses the system Phosh build and its device-specific dependencies.
  environment.systemPackages = [
    pkgs.phosh-mobile-settings
    (pkgs.writeShellApplication {
      name = "reset-battery-gauge";
      runtimeInputs = [ pkgs.i2c-tools pkgs.kmod ];
      text = ''
        if [[ $EUID -ne 0 ]]; then
          echo "Run with sudo: sudo reset-battery-gauge" >&2
          exit 1
        fi

        modprobe i2c-dev
        driver=/sys/bus/i2c/drivers/bq27xxx-battery
        device=10-0055
        echo "$device" > "$driver/unbind"
        trap 'echo "$device" > "$driver/bind"' EXIT

        # Unseal the BQ27411 and restore its volatile configuration from ROM.
        i2cset -y 10 0x55 0x00 0x8000 w
        i2cset -y 10 0x55 0x00 0x8000 w
        i2cset -y 10 0x55 0x00 0x0041 w
        sleep 3
      '';
    })
  ];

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
