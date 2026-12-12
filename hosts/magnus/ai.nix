{ lib, pkgs, ... }:
let
  network = import ../common/ai-network.nix;
in
{
  imports = [ ../common/optional/ollama.nix ];

  # AMD Navi 31, 24 GiB VRAM, observed on Magnus. No unsupported GFX override.
  services.ollama = {
    package = lib.mkForce pkgs.ollama-rocm;
    host = lib.mkForce "0.0.0.0";
  };
  systemd.services.ollama.serviceConfig.SupplementaryGroups = [ "video" ];

  # Loopback remains usable by the CLI. The unauthenticated API is otherwise
  # reachable only from Hermaeus, on the existing private LAN interface.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -i ${network.magnusInterface} -s ${network.hermaeus}/32 -p tcp --dport 11434 -j nixos-fw-accept
  '';
}
