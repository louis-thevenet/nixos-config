{ modulesPath, ... }:

{
  imports = [
    "${modulesPath}/virtualisation/qemu-vm.nix"
    ./desktop.nix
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
      "-vga none"
      "-device virtio-gpu-pci,xres=360,yres=760"
    ];
    diskImage = null;
  };

  hardware.sensor.iio.enable = true;
  services = {
    upower.enable = true;
    geoclue2.enable = true;
    desktopManager.phosh = {
      user = "developer";
      phocConfig.outputs.Virtual-1.scale = 1;
    };
  };
  systemd.services.phosh.environment.WLR_RENDERER = "pixman";

  users = {
    mutableUsers = false;
    users.developer = {
      isNormalUser = true;
      password = "1234";
      extraGroups = [ "wheel" "networkmanager" ];
    };
  };
  security.sudo.wheelNeedsPassword = false;
  system.stateVersion = "26.11";
}
