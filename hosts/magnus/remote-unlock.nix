{
  config,
  lib,
  pkgs,
  ...
}:
let
  network = import ../common/ai-network.nix;
in
{
  # Depend on the mapper device so systemd waits for LUKS rather than timing
  # out the inner filesystem's UUID after 90 seconds.
  fileSystems."/".device = lib.mkForce "/dev/mapper/luks-68843c92-e4e6-4e0d-af2d-62c083d5774c";

  boot.initrd = {
    # Observed driver for Magnus's wired enp6s0 interface.
    availableKernelModules = [ "r8169" ];
    systemd = {
      services.initrd-network-handoff = {
        description = "Clear unlock LAN configuration before NetworkManager starts";
        requiredBy = [ "initrd-switch-root.service" ];
        before = [ "initrd-switch-root.service" ];
        # networkd has stopped by this point; do not let it restore the address.
        after = [ "initrd-switch-root.target" ];
        unitConfig.DefaultDependencies = false;
        serviceConfig.Type = "oneshot";
        path = [ pkgs.iproute2 ];
        script = ''
          ip -4 address flush dev ${network.magnusInterface}
          ip -4 route flush dev ${network.magnusInterface}
          ip link set dev ${network.magnusInterface} down
        '';
      };
      network = {
        enable = true;
        networks."10-unlock-lan" = {
          matchConfig.Name = network.magnusInterface;
          address = [ "${network.magnus}/24" ];
          # Only the local LAN is needed; no default route before unlocking.
          networkConfig = {
            DHCP = "no";
            IPv6AcceptRA = false;
            LinkLocalAddressing = "no";
          };
          linkConfig.RequiredForOnline = "no";
        };
      };
    };
    network = {
      enable = true;
      # Let NetworkManager configure the interface normally after unlocking.
      flushBeforeStage2 = true;
      ssh = {
        enable = true;
        port = 2222;
        # Generate once on Magnus before rebuilding. Never reuse the stage-2 key.
        hostKeys = [ "/etc/secrets/initrd/ssh_host_ed25519_key" ];
        authorizedKeys = map (
          key:
          ''from="${network.hermaeus}",command="systemctl default",no-agent-forwarding,no-port-forwarding,no-X11-forwarding ${key}''
        ) config.users.users.louis.openssh.authorizedKeys.keys;
        extraConfig = ''
          ListenAddress 0.0.0.0
          PermitRootLogin prohibit-password
          AllowUsers root
          AllowTcpForwarding no
          AllowAgentForwarding no
          X11Forwarding no
        '';
      };
    };
  };
}
