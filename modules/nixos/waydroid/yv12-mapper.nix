{ runCommand, e2fsprogs, patchelf, python3, llvmPackages, vendorImage }:

runCommand "waydroid-yv12-mapper-overlay" {
  nativeBuildInputs = [ e2fsprogs patchelf python3 llvmPackages.clang-unwrapped llvmPackages.lld ];
} ''
  mapper=android.hardware.graphics.mapper@4.0-impl.minigbm_gbm_mesa.so
  minigbm=libminigbm_gralloc_gbm_mesa.so
  shim=libwaydroid_yv12_mapper.so
  for arch in lib lib64; do
    mkdir -p "$out/$arch/hw" "$arch"
    debugfs -R "dump /$arch/hw/$mapper $out/$arch/hw/$mapper" ${vendorImage}
    debugfs -R "dump /$arch/$minigbm $arch/$minigbm" ${vendorImage}
    # The mapper imports the three C++ getter symbols through its PLT.
    # Verify both binaries before substituting the metadata-only calls.
    if [ "$arch" = lib ]; then
      target=armv7a-linux-androideabi33
      mapperHash=96c1f970566b91ce87e1344724fdb9d077b6f1577040ff771251639f580d3321
      driverHash=f196d7d083e7fbcca552bd074266cf1dd1260292ecdb814ed554379e1fb825de
    else
      target=aarch64-linux-android33
      mapperHash=9b1be77837dc7dd4fa44ca52188ad18e09b5610b6ac3b6266ee42bbb144af2a4
      driverHash=60dc916b721ddafd4c65c257a9c703dd0d01fc9d38ff1a38143e4413a34709f3
    fi
    echo "$mapperHash  $out/$arch/hw/$mapper" | sha256sum -c -
    echo "$driverHash  $arch/$minigbm" | sha256sum -c -

    clang --target="$target" -fuse-ld=lld -std=gnu11 -O2 -ffreestanding \
      -fPIC -fno-stack-protector -nostdlib -shared \
      -Wl,--no-undefined -Wl,--allow-shlib-undefined -Wl,-soname,"$shim" \
      ${./yv12-mapper.c} "$arch/$minigbm" -o "$out/$arch/$shim"
    python3 - "$out/$arch/hw/$mapper" <<'PY'
  import pathlib
  import sys

  mapper = pathlib.Path(sys.argv[1])
  data = mapper.read_bytes()
  for getter in (
      b"_ZNK19cros_gralloc_buffer16get_plane_offsetEj\0",
      b"_ZNK19cros_gralloc_buffer16get_plane_strideEj\0",
      b"_ZNK19cros_gralloc_buffer14get_plane_sizeEj\0",
  ):
      assert data.count(getter) == 1, getter
      data = data.replace(getter, getter.replace(b"get_plane", b"fix_plane"))
  mapper.write_bytes(data)
  PY
    patchelf --add-needed "$shim" "$out/$arch/hw/$mapper"
    chmod 644 "$out/$arch/hw/$mapper" "$out/$arch/$shim"
  done
''
