{ lib, pkgs, ... }:
let
  phoneApps = with pkgs; [
    chatty
    ente-auth
    nextcloud-password-client
    snapshot
    nautilus
    loupe
    gnome-contacts
    gnome-calendar
    gnome-clocks
    gnome-calculator
    gnome-maps
    gnome-weather
    gnome-text-editor
  ];
  phoneAppServices = pkgs.buildEnv {
    name = "enchilada-app-services";
    paths = phoneApps;
    pathsToLink = [ "/share/dbus-1/services" ];
  };
in
{
  imports = [
    ./global
    ./features
  ];

  disabledModules = [ ./features/dev/yazelix.nix ];
  # Keep the fonts otherwise provided by the Yazelix module.
  home.packages = phoneApps ++ (with pkgs; [
    noto-fonts
    usbutils
    pciutils
    alsa-utils
  ]);

  programs.htop.enable = true;

  # Chatty still depends on libolm, even when used only for SMS.
  nixpkgs.config.permittedInsecurePackages = [ "olm-3.2.16" ];

  systemd.user.services = {
    calls-daemon = {
      Unit = {
        Description = "A phone dialer and call handler (daemon mode)";
        PartOf = [ "gnome-session.target" ];
        Requisite = [ "gnome-session-initialized.target" ];
        After = [ "gnome-session-initialized.target" ];
      };
      Service = {
        BusName = "org.gnome.Calls";
        ExecStart = "${pkgs.calls}/bin/gnome-calls --gapplication-service";
        Type = "dbus";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "gnome-session.target" ];
    };
    "sm.puri.Chatty-daemon" = {
      Unit = {
        Description = "SMS/MMS, Matrix and XMPP chat application (daemon mode)";
        Wants = [ "mmsd.service" ];
        PartOf = [ "gnome-session.target" ];
        Requisite = [ "gnome-session-initialized.target" ];
        After = [ "gnome-session-initialized.target" "mmsd.service" ];
      };
      Service = {
        BusName = "sm.puri.Chatty";
        ExecStart = "${pkgs.chatty}/bin/chatty --gapplication-service";
        Type = "dbus";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "gnome-session.target" ];
    };
    # Feedbackd maps the phone's three-position slider to silent, vibrate and ring.
    fbd-alert-slider = {
      Unit = {
        Description = "Feedbackd Alert Slider Handler";
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${pkgs.feedbackd}/libexec/fbd-alert-slider";
        Restart = "on-abnormal";
        RestartSec = "10s";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/http" = "waydroid-firefox-browser.desktop";
      "x-scheme-handler/https" = "waydroid-firefox-browser.desktop";
    };
  };

  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "kitty.desktop" ];
  };

  # Make session D-Bus activation independent of when the user bus starts.
  xdg.dataFile."dbus-1/services" = {
    source = "${phoneAppServices}/share/dbus-1/services";
    recursive = true;
  };

  home-config = {
    cli.commonTools.enable = true;
    dev.devTools.enable = true;
    gui.kitty.enable = true;
    desktop.stylix.enable = true;
  };

  dconf.settings = {
    # Sunshine exposes a virtual hardware keyboard even without a physical keyboard.
    "mobi/phosh/osk".ignore-hw-keyboards = true;
    "sm/puri/phosh/plugins".quick-settings = [
      "wifi-hotspot-quick-setting"
      "mobile-data-quick-setting"
      "caffeine-quick-setting"
    ];
    "org/gnome/desktop/input-sources".sources = [
      (lib.hm.gvariant.mkTuple [ "xkb" "fr" ])
    ];
    "mobi/phosh/osk/terminal".shortcuts = [
      "<ctrl>"
      "<alt>"
      "Left"
      "Down"
      "Up"
      "Right"
      "<ctrl>r"
      "Home"
      "End"
      "<ctrl>w"
      "<alt>b"
      "<alt>f"
      "<ctrl>v"
      "<ctrl>c"
      "<ctrl><shift>v"
      "<ctrl><shift>c"
      "Menu"
    ];
  };

  # Apply GTK, wallpaper and terminal theming without GNOME Shell or KDE themes.
  stylix.targets = {
    gnome.colors.enable = false;
    kde.enable = false;
  };
}
