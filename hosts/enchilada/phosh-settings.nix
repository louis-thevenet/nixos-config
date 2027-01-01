{ pkgs, ... }:

let
  tweaks = pkgs.fetchzip {
    url = "https://gitlab.nura.eco/postmarketOS/postmarketos-tweaks-setting-definitions/-/archive/7ebf3b612811c6fc6c485d90601d020c51956391/postmarketos-tweaks-setting-definitions-7ebf3b612811c6fc6c485d90601d020c51956391.tar.gz";
    hash = "sha256-VlQjVrMUL1B1ubei149nvbkuqiG2jblR8FtUCBtt1uI=";
  };
  definitions = pkgs.runCommand "phosh-tweaks-definitions" { } ''
    mkdir -p $out
    cp ${tweaks}/{appearance,fonts,input,phosh,power}.yml $out/
  '';
in
{
  environment.systemPackages = [
    (pkgs.phosh-mobile-settings.overrideAttrs (old: {
      # The additional Power panel reads GNOME Settings Daemon schemas.
      buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.gnome-settings-daemon ];
      mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Dtweaks-data-dir=${definitions}" ];
    }))
  ];

  programs.dconf.profiles.user.databases = [
    {
      settings."phosh/mobi/MobileSettings".enable-conf-tweaks = true;
    }
  ];
}
