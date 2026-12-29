{
  imports = [ ../common/optional/sunshine.nix ];

  services.sunshine = {
    enable = true;
    streamingInterfaces = [ "wlan0" ];
    settings = {
      sunshine_name = "Enchilada";
      # Phoc exposes the wlroots screencopy protocol.
      capture = "wlr";
      # Qualcomm Venus is not exposed through Sunshine's encoder backends.
      encoder = "software";
      sw_preset = "ultrafast";
      hevc_mode = 1;
      av1_mode = 1;
    };
    applications.apps = [
      {
        name = "Phone";
        image-path = "desktop.png";
      }
    ];
  };
}
