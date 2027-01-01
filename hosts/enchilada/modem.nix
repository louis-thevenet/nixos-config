{ ... }:

{
  programs.calls.enable = true;
  services.mmsd.enable = true;
  systemd.user.services.mmsd.wantedBy = [ "default.target" ];

  # Restore the tested RED by SFR IMS setup after the SIM is unlocked.
  mobile.quirks.qualcomm.sdm845-modem.volte = {
    enable = true;
    operatorCode = "20810";
    # ROW_Commercial, from this phone's installed modem profiles.
    profileId = "E2:A7:28:7E:88:0D:DE:E8:97:5D:5F:1E:7A:47:C2:4A:02:72:22:C2";
  };
}
