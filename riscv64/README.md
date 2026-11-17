# Kopuz on riscv64

Cross-compiles Kopuz (the `kopuz` GPUI app, the `kopuzd` daemon and
`kopuzctl`) for riscv64 Linux. Tested on a StarFive VisionFive 2 (JH7110,
PowerVR BXE-4-32) running StarFive's Debian image, glibc 2.36: GNOME Wayland,
rendering on the GPU through GLES 3.2.

## Build (from macOS or Linux)

Requires rustup, zig and cargo-zigbuild.

```sh
riscv64/sysroot.sh user@board   # one-time: copies headers and libs from the device
riscv64/build.sh
```

Binaries land in `target/riscv64gc-unknown-linux-gnu/release/`. Install all
three binaries side by side, since the app spawns `kopuzd` from its own
directory:

```sh
sudo mkdir -p /opt/kopuz && sudo cp kopuz kopuzd kopuzctl /opt/kopuz/
```

## Source changes for riscv64

| Change | Why |
|---|---|
| `daemon/server`: `deno_core` and `rustypipe-botguard` skipped on riscv64, like on Android | V8 has no riscv64 build. YouTube signature deciphering uses the existing subprocess JS engine, so `node`, `deno`, `bun` or `qjs` must be on `PATH`. PoToken minting is unavailable, as on Android. |
| `daemon/core/src/boot.rs`: no V8 platform init on riscv64 | Follows from the above. |
| `daemon/kopuzd`: `libsqlite3-sys` with `bundled` on riscv64 | Debian's SQLite 3.40 lacks `unhex()`, which the migrations use. |
| `vendor/gpui-pre-wgpu`: vectorized `linear_srgb_to_oklab` in `shaders.wgsl` | PowerVR's GLES compiler (DDK 1.19) rejects the quads vertex shader when the scalar `pow()` form is used. The `mat3` and `vec3` `pow` form is equivalent and compiles. |

## Notes for the VisionFive 2

- The IMG Vulkan driver exposes Wayland and XCB surface extensions, but its ICD
  doesn't export `vkGetPhysicalDeviceSurfaceSupportKHR`. wgpu therefore can't
  present with Vulkan and falls back to GLES.
- Build scripts use `zig ar`, because macOS `ar` writes archives that lld can't
  index. When that happens the linker silently falls back to sysroot libraries.
