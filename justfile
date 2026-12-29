hostname := shell('hostname')

full-update:
    nix flake update
    just switch-nixos switch-hm

switch-nixos:
    sudo bash -c 'nixos-rebuild switch --flake .#{{hostname}} --impure -v |& nom'
switch-hm:
    home-manager switch --flake .#louis@{{hostname}} -b backup |& nom

remote-switch-nixos HOST ADDR PORT:
    # Remote build and deploy NixOS config
    NIX_SSHOPTS="-p {{PORT}}" nixos-rebuild switch --flake .#{{HOST}} --target-host louis@{{ADDR}} --ask-sudo-password -v --impure
remote-switch-hm HOST ADDR PORT:
    home-manager build --flake .#louis@{{HOST}} |& nom
    NIX_SSHOPTS="-p {{PORT}}" nix copy --to ssh://{{ADDR}} ./result
    ssh {{ADDR}} -p {{PORT}} "$(readlink -f ./result)/activate"

# Build a complete bootstrap installation image.
phone-build:
    nom build .#phone-images -o result-phone

phone-kernel:
    nom build .#phone-kernel -o result-phone-kernel

phone-boot-image:
    nom build .#phone-boot-image -o result-phone-boot

phone-debug-image:
    nom build .#phone-debug-boot-image -o debug-boot.img

phone-debug-boot: phone-debug-image
    fastboot boot debug-boot.img

phone-vm:
    nix run .#phone-vm

phone-devices:
    fastboot devices
    adb devices -l

# Full installation. This overwrites userdata.
phone-flash:
    test -r result-phone/boot.img && test -r result-phone/system.img
    fastboot flash --slot=all boot result-phone/boot.img
    fastboot -S 128M flash userdata result-phone/system.img
    fastboot reboot

# Overwrite userdata only.
phone-flash-system:
    fastboot -S 128M flash userdata result-phone/system.img

# Update the kernel and initramfs without replacing userdata.
phone-flash-boot: phone-boot-image
    fastboot flash --slot=all boot result-phone-boot

phone-adb-shell:
    adb shell

phone-check-rootfs:
    adb shell 'e2fsck -fn /dev/disk/by-label/NIXOS_SYSTEM'

phone-adb-reboot:
    adb shell 'sync; reboot'
