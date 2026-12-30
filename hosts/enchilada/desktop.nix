{ lib, pkgs, ... }:

{
  services.desktopManager.phosh = {
    enable = true;
    group = "users";
  };

  services.xserver.xkb.layout = "fr";

  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "kitty.desktop" ];
  };

  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/input-sources".sources = [
          (lib.gvariant.mkTuple [ "xkb" "fr" ])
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
    }
  ];

  nixpkgs.overlays = [
    (final: prev: {
      stevia = prev.stevia.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          terminal=$(find . -name terminal.json)
          french=$(dirname "$terminal")/fr.json

          # Reuse the French letter rows while preserving terminal-specific keys.
          ${lib.getExe final.buildPackages.jq} --slurpfile french "$french" '
            .locale = "fr" |
            reduce range(0; 2) as $level (.;
              .levels[$level].rows[0] |= (.[0:1] + $french[0].levels[$level].rows[0]) |
              .levels[$level].rows[1] |= (.[0:1] + $french[0].levels[$level].rows[1] + .[-1:]) |
              .levels[$level].rows[2] = $french[0].levels[$level].rows[2]
            )
          ' "$terminal" > "$terminal.new"
          mv "$terminal.new" "$terminal"
        '';
      });
    })
  ];

  environment.systemPackages = with pkgs; [
    git
    vim
    htop
    usbutils
    pciutils
    alsa-utils
    kitty
    firefox

    # Install D-Bus activation files with the system so Phosh can launch
    # these apps independently of Home Manager profile switches.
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
}
