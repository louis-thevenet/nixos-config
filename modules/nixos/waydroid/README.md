# Waydroid on enchilada

Import this directory and set `mobile.waydroid.enable = true` on an ARM64
phone with binderfs, memfd, PSI, loop, overlayfs and container networking.
The module uses iptables and filters IPv4 forwarding. Review the forwarding
rules if the phone also acts as a router or hotspot.

After switching NixOS, open Waydroid in Phosh or run `waydroid show-full-ui`
from the graphical session. The container manager initializes the images
before serving D-Bus requests. Android itself starts on demand.
Use `waydroid session stop` to stop it.

Check the first launch with `waydroid status` and
`journalctl -b -u waydroid-container`. Verify networking inside Android
and check that the phone's SSH service is unreachable from Android.
Test audio, suspend, calls and mobile data on the device.

## Updating

1. Check both OTA manifests linked in `images.nix`. Update filenames and
   SHA-256 values together, keeping the ARM64 VANILLA and MAINLINE images
   on the same LineageOS release.
2. Back up important Android data and stop the session before switching.
3. Rebuild NixOS. The service refreshes the generated LXC configuration
   offline when the package or either image changes.

The Nix store holds the read-only images. Runtime state in
`/var/lib/waydroid` and `~/.local/share/waydroid` persists independently
of system generations. A NixOS rollback does not undo Android data
migrations. Avoid forced initialization, which can discard overlay changes.

## Launching and managing applications

The enchilada Home Manager profile supplies a Waydroid launcher with a
Stop Android action. Its desktop ID matches upstream so Phosh displays
one entry. Switch both NixOS and Home Manager when setting up a new phone.

Declare apps under `mobile.waydroid.apps` as in `hosts/enchilada/default.nix`.
Each key is an Android package ID. Supply the numeric Android versionCode
and a fixed-output APK derivation. Use standalone APKs compatible with
ARM64 and Android 13. Only put public files in the Nix store.

When Waydroid starts, the service waits for Android to finish booting and
installs missing or older packages for Android user 0. Removing an entry
stops managing it and preserves its data. Newer installed versions stay
in place. To diagnose a failed install, see
`journalctl -b -u waydroid-apps`. To retry while Android is running, use
`sudo systemctl start waydroid-apps`.

## Google Play services

The default `mobile.waydroid.systemType = "VANILLA";` keeps the original
system image. Set it to `"GAPPS"` to select the pinned Google-enabled
image instead. Back up Android data first. Switching variants may require
a clean Android profile. The module never wipes data or signs into Google.
Play account setup and any required device registration remain interactive.

## Google Play applications

Use `mobile.waydroid.playStoreApps = [ "com.discord" ];` to install missing
free Play Store applications when Android starts. The module pins the
goopdl downloader and obtains Android 13 ARM64 APKs from Google Play using
anonymous authentication. The downloader checks the file digests supplied
by Google. Android installs all APK splits together in one session.

This option declares application presence. It downloads the available
version at runtime, does not update an already installed application,
and does not uninstall applications when removed from the list.
The anonymous token service and Play Store must be reachable.
Applications requiring expansion files are outside this installer's scope.
