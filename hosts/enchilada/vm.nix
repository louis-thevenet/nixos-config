{ modulesPath, ... }:

{
  imports = [
    "${modulesPath}/virtualisation/qemu-vm.nix"
    ./desktop.nix
    ./phone.nix
    ../common/optional/stylix.nix
  ];

  networking = {
    hostName = "enchilada-vm";
    networkmanager.enable = true;
  };
  services.openssh.enable = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  virtualisation = {
    memorySize = 4096;
    cores = 4;
    diskSize = 16384;
    graphics = true;
    qemu.options = [
      "-serial stdio"
      "-vga none"
      "-device virtio-gpu-pci,xres=360,yres=760"
    ];
    diskImage = null;
    sharedDirectories.phone-credentials = {
      source = "\"$PHONE_VM_CREDENTIALS\"";
      target = "/run/phone-credentials";
    };
  };

  hardware.sensor.iio.enable = true;
  services = {
    upower.enable = true;
    geoclue2.enable = true;
    desktopManager.phosh = {
      user = "louis";
      phocConfig.outputs.Virtual-1.scale = 1;
    };
  };
  systemd.services.phosh.after = [ "systemd-logind.service" ];
  systemd.services.phosh.requires = [ "systemd-logind.service" ];
  systemd.services.phosh.environment = {
    WLR_RENDERER = "pixman";
  };
  systemd.services."serial-getty@ttyS0".wantedBy = [ "multi-user.target" ];

  users = {
    mutableUsers = false;
    users.louis = {
      isNormalUser = true;
      hashedPasswordFile = "/run/phone-credentials/password-hash";
      extraGroups = [ "wheel" "networkmanager" "feedbackd" ];
    };
  };
  security.sudo.wheelNeedsPassword = false;
  system.stateVersion = "26.11";
}
