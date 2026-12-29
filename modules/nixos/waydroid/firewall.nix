{ config, lib, ... }:

{
  config = lib.mkIf config.mobile.waydroid.enable {
    systemd.services.waydroid-container = {
      after = [ "firewall.service" ];
      requires = [ "firewall.service" ];
    };

    # Keep enchilada's iptables backend. Its kernel lacks NFT_FIB_IPV4/6,
    # required by the NixOS nftables reverse-path filter.
    networking.firewall = {
      enable = true;
      extraCommands = ''
        # Insert before NixOS' trusted interface and global SSH accepts.
        ip46tables -I nixos-fw 1 -i waydroid0 -j DROP
        iptables -w -I nixos-fw 1 -i waydroid0 -p udp --dport 67 -j ACCEPT
        iptables -w -I nixos-fw 1 -i waydroid0 -p udp --dport 53 -j ACCEPT
        iptables -w -I nixos-fw 1 -i waydroid0 -p tcp --dport 53 -j ACCEPT

        # Waydroid enables IPv4 forwarding and prepends broad ACCEPT rules
        # to filter/FORWARD. Filter earlier, in mangle, so only Android can
        # initiate forwarded traffic and the phone cannot route Wi-Fi to WWAN.
        iptables -w -t mangle -N waydroid-forward
        iptables -w -t mangle -A waydroid-forward -i waydroid0 ! -o waydroid0 -j RETURN
        iptables -w -t mangle -A waydroid-forward -o waydroid0 -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN
        iptables -w -t mangle -A waydroid-forward -j DROP
        iptables -w -t mangle -I FORWARD 1 -j waydroid-forward
      '';
      extraStopCommands = ''
        iptables -w -t mangle -D FORWARD -j waydroid-forward 2>/dev/null || true
        iptables -w -t mangle -F waydroid-forward 2>/dev/null || true
        iptables -w -t mangle -X waydroid-forward 2>/dev/null || true
      '';
    };
  };
}
