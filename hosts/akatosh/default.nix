{ pkgs, ... }: {
  imports = [
    ./hardware-configuration.nix
    ./sops.nix
    # ./howdy.nix
    ./session.nix
    ../common/global
    ../common/optional/services.nix
    ../common/optional/impermanence-disko.nix
    ../common/optional/niri.nix
    ../common/optional/tlp.nix
    ../common/optional/kanata.nix
    ../common/optional/xdg.nix
    ../common/optional/stylix.nix
    ../common/optional/nix-index.nix

  ];
  networking.hostName = "akatosh";

  environment.systemPackages = [ pkgs.moonlight-qt ];

  networking.firewall.allowedTCPPorts = [
    1234 # Lmstudio
  ];
  programs.steam.enable = true;
  programs.gamescope.enable = true;
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  hardware = {
    bluetooth.enable = true; # enables support for Bluetooth
    bluetooth.powerOnBoot = true; # powers up the default Bluetooth controller on boot
    graphics.enable = true;
  };
  services = {
    udisks2.enable = true;
    asusd.enable = true;
  };
}
