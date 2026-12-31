{ runCommand, stdenv, e2fsprogs, patchelf, systemImage, vendorImage }:

runCommand "waydroid-yv12-gralloc-overlay" {
  nativeBuildInputs = [ stdenv.cc e2fsprogs patchelf ];
} ''
  mkdir -p "$out/lib64/hw" android-libs
  real="$out/lib64/hw/gralloc.minigbm_gbm_mesa.real.so"
  debugfs -R "dump /lib64/hw/gralloc.minigbm_gbm_mesa.so $real" ${vendorImage}
  # The gralloc0 ABI is verified against the pinned October 2026 vendor image.
  echo "38ad9dc96d400a5231c1ce6f7e68348b4e44ed6300c0568268b7a49158c165bc  $real" | sha256sum -c -
  for library in libc libdl; do
    debugfs -R "dump /system/apex/com.android.runtime/lib64/bionic/$library.so android-libs/$library.so" ${systemImage}
    test -s "android-libs/$library.so"
  done

  # Build a freestanding Android HAL shim against the image's Bionic libraries,
  # not the host's glibc. The original allocator remains responsible for buffers.
  $CC -std=c11 -O2 -ffreestanding -fPIC -fno-stack-protector -nostdlib -shared \
    -Wl,--no-undefined -Wl,--allow-shlib-undefined \
    -Wl,-soname,gralloc.yv12_shim.so \
    ${./yv12-gralloc.c} android-libs/libdl.so android-libs/libc.so \
    -o "$out/lib64/hw/gralloc.minigbm_gbm_mesa.so"
  patchelf --remove-rpath "$out/lib64/hw/gralloc.minigbm_gbm_mesa.so"
  test -s "$out/lib64/hw/gralloc.minigbm_gbm_mesa.so"
  chmod 644 "$real" "$out/lib64/hw/gralloc.minigbm_gbm_mesa.so"
''
