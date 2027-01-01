{
  lib,
  stdenv,
  fetchurl,
  fetchzip,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  python3,
  roboto,
  gtk3,
  glib,
  fontconfig,
  libepoxy,
  libsecret,
  libglvnd,
  zlib,
}:

let
  version = "26.12.26";
  platform = {
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-GrofTTrsHufT7PT6OgwqagxifP9WZ9Ckl2YE4vM+otw=";
    };
    x86_64-linux = {
      arch = "x86";
      hash = "sha256-QNLsDLT05Le4LLxIlScSXIM0C2EAoI6TDIdT6YW0fkc=";
    };
  }.${stdenv.hostPlatform.system} or (throw "Unsupported Nextcloud Password Client platform");
  desktopId = "com.gitlab.j0chn.nextcloud_password_client";
  source = fetchzip {
    url = "https://gitlab.com/j0chn/nextcloud_password_client/-/archive/v${version}/nextcloud_password_client-v${version}.tar.gz";
    hash = "sha256-5bVJQCncOtpKlHhq1kSteIv5XZ/+nLnWvYih6qV/qzY=";
  };
in
stdenv.mkDerivation {
  pname = "nextcloud-password-client";
  inherit version;

  src = fetchurl {
    url = "https://gitlab.com/api/v4/projects/30298940/packages/generic/nextcloud_password_client/${version}/nextcloud_password_client-linux-${platform.arch}.tar.gz";
    inherit (platform) hash;
  };
  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook makeWrapper wrapGAppsHook3 python3 ];
  buildInputs = [
    stdenv.cc.cc.lib
    gtk3
    glib
    fontconfig
    libepoxy
    libsecret
    libglvnd
    zlib
  ];

  dontBuild = true;
  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    bundle="$out/libexec/nextcloud-password-client"
    mkdir -p "$bundle" "$out/bin"
    cp -r nextcloud_password_client lib data "$bundle/"

    fontDirectory="$bundle/data/flutter_assets/fonts"
    install -Dm644 ${roboto}/share/fonts/truetype/Roboto-Regular.ttf \
      "$fontDirectory/Roboto-Regular.ttf"
    install -Dm644 ${roboto}/share/fonts/truetype/Roboto-Bold.ttf \
      "$fontDirectory/Roboto-Bold.ttf"
    python3 - "$bundle/data/flutter_assets/FontManifest.json" <<'PY'
import json
import sys
from pathlib import Path

manifest_path = Path(sys.argv[1])
manifest = json.loads(manifest_path.read_text())
manifest.append({
    "family": "Roboto",
    "fonts": [
        {"asset": "fonts/Roboto-Regular.ttf", "weight": 400},
        {"asset": "fonts/Roboto-Bold.ttf", "weight": 700},
    ],
})
manifest_path.write_text(json.dumps(manifest, separators=(",", ":")))
PY

    install -Dm644 ${source}/desktop_files/${desktopId}.desktop \
      "$out/share/applications/${desktopId}.desktop"
    install -Dm644 ${source}/desktop_files/npc_logo.svg \
      "$out/share/icons/hicolor/scalable/apps/${desktopId}.svg"
    install -Dm644 ${source}/desktop_files/${desktopId}.metainfo.xml \
      "$out/share/metainfo/${desktopId}.metainfo.xml"

    makeWrapper "$bundle/nextcloud_password_client" \
      "$out/bin/nextcloud_password_client" \
      --prefix LD_LIBRARY_PATH : "$bundle/lib:${lib.makeLibraryPath [ libglvnd zlib ]}"

    runHook postInstall
  '';

  preFixup = ''
    addAutoPatchelfSearchPath "$out/libexec/nextcloud-password-client/lib"
  '';

  meta = {
    description = "Desktop client for the Nextcloud Passwords app";
    homepage = "https://gitlab.com/j0chn/nextcloud_password_client";
    changelog = "https://gitlab.com/j0chn/nextcloud_password_client/-/releases/v${version}";
    license = lib.licenses.wtfpl;
    mainProgram = "nextcloud_password_client";
    platforms = [ "aarch64-linux" "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
