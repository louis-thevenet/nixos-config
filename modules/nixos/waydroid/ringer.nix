{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.waydroid;
  network = "/run/waydroid-lxc/network_up";
  sync = pkgs.writeShellApplication {
    name = "waydroid-ringer-sync";
    runtimeInputs = [ pkgs.coreutils pkgs.glib pkgs.lxc pkgs.systemd pkgs.util-linux ];
    text = builtins.readFile ./ringer-sync.sh;
  };
in
{
  options.mobile.waydroid.feedbackProfileUser = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Desktop user whose Feedbackd profile controls Android's ringer mode.";
  };

  config = lib.mkIf (cfg.enable && cfg.feedbackProfileUser != null) {
    systemd.paths.waydroid-ringer-sync = {
      wantedBy = [ "multi-user.target" ];
      pathConfig.PathChanged = network;
    };

    systemd.services.waydroid-ringer-sync = {
      description = "Synchronize Waydroid ringer mode with Feedbackd";
      wantedBy = [ "multi-user.target" ];
      after = [ "waydroid-container.service" ];
      partOf = [ "waydroid-container.service" ];
      unitConfig.ConditionPathExists = network;
      serviceConfig = {
        ExecStart = "${lib.getExe sync} ${lib.escapeShellArg cfg.feedbackProfileUser}";
        Restart = "on-failure";
        RestartSec = 3;
      };
    };
  };
}
