{
  config,
  lib,
  ...
}:
let
  network = import ../../common/ai-network.nix;
  privateRanges = [
    "10.0.0.0/8"
    "172.16.0.0/12"
    "192.168.0.0/16"
    "169.254.0.0/16"
    "100.64.0.0/10"
  ];
in
{
  # Isolated workspace; only its own API key is mounted from the host.
  containers.ai-terminal = {
    autoStart = true;
    privateNetwork = true;
    hostAddress = network.terminalHost;
    localAddress = network.terminal;
    bindMounts."/etc/open-terminal.env" = {
      hostPath = config.sops.templates."ai-terminal.env".path;
      isReadOnly = true;
    };
    config = { pkgs, ... }: {
      system.stateVersion = "26.05";
      nixpkgs.config.allowUnfree = true;
      networking = {
        useHostResolvConf = false;
        nameservers = [
          "1.1.1.1"
          "9.9.9.9"
        ];
        enableIPv6 = false;
        firewall = {
          enable = true;
          extraCommands = ''
            iptables -A nixos-fw -s ${network.terminalHost}/32 -p tcp --dport 8000 -j nixos-fw-accept
          '';
        };
      };
      users.groups.ai = { };
      users.users.ai = {
        isNormalUser = true;
        group = "ai";
        home = "/home/ai";
        createHome = true;
      };
      environment.systemPackages = with pkgs; [
        codex
        gitMinimal
      ];
      # The terminal mounts its own writable store, without the host daemon.
      nix = {
        enable = true;
        daemon.enable = false;
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          build-users-group = "";
          # Builds run as ai under the service/container restrictions. Nspawn's
          # protected /proc prevents an additional Nix build sandbox.
          sandbox = false;
          max-jobs = 2;
          cores = 2;
        };
      };
      environment.variables.NIX_REMOTE = lib.mkForce "local";
      environment.etc."codex/config.toml".text = ''
        forced_login_method = "chatgpt"
        cli_auth_credentials_store = "file"
        approval_policy = "on-request"
        sandbox_mode = "workspace-write"
        [sandbox_workspace_write]
        network_access = false
      '';
      systemd.services.open-terminal = {
        description = "Open Terminal with Codex in an isolated personal workspace";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        path = with pkgs; [
          codex
          gitMinimal
          bash
          coreutils
          ripgrep
          nix
        ];
        environment = {
          HOME = "/home/ai";
          SHELL = "${pkgs.bash}/bin/bash";
          NIX_REMOTE = "local";
          OPEN_TERMINAL_START_DIR = "/home/ai/workspace";
          OPEN_TERMINAL_ENABLE_BROWSER = "false";
          OPEN_TERMINAL_ENABLE_DESKTOP = "false";
          OPEN_TERMINAL_CORS_ALLOWED_ORIGINS = "https://${network.domain}";
        };
        preStart = ''
          mkdir -p /home/ai/.codex /home/ai/workspace
          # Keep the policy declarative while credentials stay in the home.
          ln -sfn /etc/codex/config.toml /home/ai/.codex/config.toml

          privateRoot=/home/ai/.local/share/nix/root
          sourceState=/home/ai/.local/share/nix/source-state
          mkdir -p "$sourceState" "$privateRoot/nix/var/nix/gcroots"
          ln -sfn /nix/var/nix/db "$sourceState/db"
          systemPath=$(readlink -f /run/current-system)
          # Seed only the deployed container closure, reading the shared DB
          # without its daemon. Locally built system paths are unsigned.
          nix --store "local?root=$privateRoot" \
            --extra-experimental-features read-only-local-store copy \
            --no-check-sigs --from "local?read-only=true&state=$sourceState" \
            "$systemPath"
          ln -sfn "$systemPath" "$privateRoot/nix/var/nix/gcroots/terminal-system"
        '';
        serviceConfig = {
          User = "ai";
          Group = "ai";
          WorkingDirectory = "/home/ai";
          EnvironmentFile = "/etc/open-terminal.env";
          # A private mount at /nix avoids the extra PID namespace required by
          # relocated-store builds; the host store remains read-only outside.
          ExecStart = lib.concatStringsSep " " [
            "${pkgs.bubblewrap}/bin/bwrap"
            "--unshare-user --die-with-parent"
            "--ro-bind / / --bind /home/ai /home/ai"
            "--bind /home/ai/.local/share/nix/root/nix /nix"
            "--tmpfs /tmp --dev-bind /dev /dev"
            "--setenv NIX_REMOTE local"
            "${lib.getExe pkgs.open-terminal} run --host ${network.terminal} --port 8000"
          ];
          Restart = "on-failure";
          UMask = "0077";
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ReadWritePaths = [ "/home/ai" ];
          InaccessiblePaths = [ "-/nix/var/nix/daemon-socket" ];
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectKernelTunables = true;
          ProtectKernelModules = true;
          ProtectControlGroups = true;
          CapabilityBoundingSet = "";
          # Allow Codex's own user/mount namespaces; never bypass its sandbox.
          MemoryMax = "4G";
          TasksMax = 512;
          CPUQuota = "200%";
        };
      };
    };
  };

  networking.nat = {
    enable = true;
    externalInterface = network.hermaeusInterface;
    internalInterfaces = [ "ve-ai-terminal" ];
  };

  # Public provider access is needed for ChatGPT login/inference. Deny new
  # connections from the workspace to the host/LAN, and routed ingress to it.
  networking.firewall.extraCommands = ''
    iptables -I nixos-fw 1 -i ve-ai-terminal -m conntrack --ctstate NEW -j nixos-fw-refuse
    iptables -N ai-terminal-egress 2>/dev/null || true
    iptables -F ai-terminal-egress
    ${lib.concatMapStringsSep "\n" (range: ''
      iptables -A ai-terminal-egress -d ${range} -j REJECT
    '') privateRanges}
    iptables -C FORWARD -i ve-ai-terminal -j ai-terminal-egress 2>/dev/null || iptables -I FORWARD 1 -i ve-ai-terminal -j ai-terminal-egress
    iptables -C FORWARD -o ve-ai-terminal -m conntrack --ctstate NEW -j DROP 2>/dev/null || iptables -I FORWARD 1 -o ve-ai-terminal -m conntrack --ctstate NEW -j DROP
  '';
  networking.firewall.extraStopCommands = ''
    iptables -D FORWARD -i ve-ai-terminal -j ai-terminal-egress 2>/dev/null || true
    iptables -D FORWARD -o ve-ai-terminal -m conntrack --ctstate NEW -j DROP 2>/dev/null || true
    iptables -F ai-terminal-egress 2>/dev/null || true
    iptables -X ai-terminal-egress 2>/dev/null || true
  '';
}
