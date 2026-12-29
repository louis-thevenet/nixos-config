{ fetchurl, runCommand, unzip }:

let
  # Pin the URL and SHA-256 (the "id" field) from the official ARM64 OTA
  # manifests together. System and vendor releases have independent dates.
  image =
    kind: path: filename: sha256:
    let
      archive = fetchurl {
        name = filename;
        url = "https://sourceforge.net/projects/waydroid/files/images/${path}/${filename}/download";
        inherit sha256;
      };
    in
    runCommand "waydroid-${kind}.img" { } ''
      ${unzip}/bin/unzip -p ${archive} ${kind}.img > "$out"
      test -s "$out"
    '';
in
{
  # https://ota.waydro.id/system/lineage/waydroid_arm64/VANILLA.json
  VANILLA = image "system" "system/lineage/waydroid_arm64"
    "lineage-20.0-20260927-VANILLA-waydroid_arm64-system.zip"
    "5fb8179ed4455f45919c5a2bfbfdd1591619295994ad321217f03bb1dcfc53a7";

  # https://ota.waydro.id/system/lineage/waydroid_arm64/GAPPS.json
  GAPPS = image "system" "system/lineage/waydroid_arm64"
    "lineage-20.0-20260927-GAPPS-waydroid_arm64-system.zip"
    "a892171f65209078d44f4b85151143665d89ffecf0e6e1c189908937fca155e8";

  # https://ota.waydro.id/vendor/waydroid_arm64/MAINLINE.json
  vendor = image "vendor" "vendor/waydroid_arm64"
    "lineage-20.0-20261022-MAINLINE-waydroid_arm64-vendor.zip"
    "89d5fb9a5c977adcc9fc7755483d3762c397b9c8579524f9d1df052b51c83fb3";
}
