{ inputs, config, ... }:

{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  sops = {
    defaultSopsFile = ../common/secrets.yaml;
    age.keyFile = "${config.users.users.louis.home}/.config/sops/age/keys.txt";
    # Keep the shared user module's secret name, but read the phone's PIN.
    secrets."sys-passphrase" = {
      key = "phone-pin";
      neededForUsers = true;
    };
  };
}
