{ config, pkgs, ... }:
let
  niriSession = "${config.programs.niri.package}/bin/niri-session";
in
{
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings = {
      # niri-session initializes the user's login shell itself. Avoid greetd's
      # extra POSIX .profile pass (which contains stale rustup installer hooks).
      general.source_profile = false;
      # Start the real local graphical session once at boot, after LUKS unlock.
      initial_session = {
        user = "louis";
        command = niriSession;
      };
      # Logging out returns to an authenticated login instead of auto-login.
      default_session = {
        user = "greeter";
        command = "${pkgs.greetd}/bin/agreety --cmd ${niriSession}";
      };
    };
  };

  # Keep the graphical environment imported by niri-session in the user manager.
  systemd.user.services.niri = {
    enableDefaultPath = false;
    # Extend the packaged unit even when it is only in the system profile.
    overrideStrategy = "asDropin";
  };
}
