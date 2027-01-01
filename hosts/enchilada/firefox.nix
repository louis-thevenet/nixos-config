{ pkgs, ... }:

let
  mobileConfig = pkgs.fetchzip {
    url = "https://gitlab.nura.eco/postmarketOS/mobile-config-firefox/-/archive/cba28b1381045f5beb0e153f4d43dc273ebe3df6/mobile-config-firefox-cba28b1381045f5beb0e153f4d43dc273ebe3df6.tar.gz";
    hash = "sha256-hc9qo4+5BQ8L+3RpvGy/lN5pZCVZraRsdG1Oaq79y3s=";
  };
  mobileFiles = pkgs.runCommand "mobile-config-firefox" { } ''
    mkdir -p $out
    cp -r ${mobileConfig}/src/modules/. $out/
    cp -r ${mobileConfig}/src/themes $out/
    substitute ${mobileConfig}/src/mobile-config-autoconfig.js $out/autoconfig.js \
      --replace-fail /usr/lib/mobile-config-firefox $out
  '';
in
{
  programs.firefox = {
    enable = true;
    package = pkgs.firefox.override {
      extraPoliciesFiles = [ "${mobileConfig}/src/policies.json" ];
      extraAutoConfig = ''
        pref("general.config.sandbox_enabled", false);
        pref("browser.uidensity", 2);
        pref("media.webrtc.camera.allow-pipewire", true);
      '';
    };
    autoConfigFiles = [ "${mobileFiles}/autoconfig.js" ];
  };

  programs.dconf.profiles.user.databases = [
    {
      settings."sm/puri/phosh".force-adaptive = [ "firefox.desktop" "firefox-esr.desktop" "io.github.kolunmi.Bazaar.desktop" ];
    }
  ];

  xdg.mime.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
  };
}
