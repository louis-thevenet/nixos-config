{ pkgs, ... }:
let
  network = import ../common/ai-network.nix;
in
{
  # Match the physical card before predictable-name renaming in the initrd.
  # NixOS copies these .link files into the initrd as well.
  systemd.network.links."10-magnus-lan" = {
    matchConfig.PermanentMACAddress = network.magnusMac;
    linkConfig = {
      Name = network.magnusInterface;
      WakeOnLan = "magic";
    };
  };

  # The existing wired profile uses "default". Tell NetworkManager to keep
  # magic-packet wake enabled when activating it (64 = NM's magic flag).
  networking.networkmanager.connectionConfig."ethernet.wake-on-lan" = 64;
  environment.systemPackages = [ pkgs.ethtool ];
}
