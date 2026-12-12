{ pkgs, ... }:
let
  network = import ../common/ai-network.nix;
in
{
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "wake-magnus";
      runtimeInputs = [ pkgs.wakeonlan ];
      text = ''
        exec wakeonlan -i 192.168.1.255 ${network.magnusMac}
      '';
    })
  ];
}
