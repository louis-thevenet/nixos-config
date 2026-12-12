{ pkgs, ... }:
{
  # The dedicated server is Windows-only.  The launcher in
  # ~/src/spaceengineers runs it under Wine in a Docker container.
  virtualisation.docker.enable = true;

  environment.systemPackages = with pkgs; [
    docker-compose
    unzip
  ];

  # Keep these declared even though hermaeus currently disables its firewall,
  # so the server keeps working if the firewall is enabled later.
  networking.firewall.allowedUDPPorts = [
    27016 # Space Engineers game traffic
    8766 # Steam networking
  ];
}
