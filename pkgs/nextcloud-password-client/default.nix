{
  lib,
  stdenv,
  fetchurl,
  fetchzip,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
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

  nativeBuildInputs = [ autoPatchelfHook makeWrapper wrapGAppsHook3 ];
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

    install -Dm644 ${source}/desktop_files/${desktopId}.desktop \
      "$out/share/applications/${desktopId}.desktop"
    install -Dm644 ${source}/desktop_files/npc_logo.svg \
      "$out/share/icons/hicolor/scalable/apps/${desktopId}.svg"
    install -Dm644 ${source}/desktop_files/${desktopId}.metainfo.xml \
      "$out/share/metainfo/${desktopId}.metainfo.xml"

    runHook postInstall
  '';

  preFixup = ''
    addAutoPatchelfSearchPath "$out/libexec/nextcloud-password-client/lib"
  '';

  postFixup = ''
    makeWrapper "$out/libexec/nextcloud-password-client/nextcloud_password_client" \
      "$out/bin/nextcloud_password_client" \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : "$out/libexec/nextcloud-password-client/lib:${lib.makeLibraryPath [ libglvnd zlib ]}"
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
