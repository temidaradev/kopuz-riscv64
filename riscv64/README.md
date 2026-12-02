# Kopuz on riscv64

Cross-compiles Kopuz (the `kopuz` GPUI app, the `kopuzd` daemon and
`kopuzctl`) for riscv64 Linux. Tested on a StarFive VisionFive 2 (JH7110,
PowerVR BXE-4-32) running StarFive's Debian image, glibc 2.36: KDE Plasma
Wayland, rendering on the GPU through GLES 3.2.

## Build (from macOS or Linux)

Requires rustup, zig and cargo-zigbuild.

```sh
git submodule update --init --recursive
riscv64/sysroot.sh user@board   # one-time: copies headers and libs from the device
riscv64/build.sh
```

`build.sh` builds `kopuzd` and `kopuzctl` from this workspace, then the app
from the `apps/kopuz` submodule against this checkout, with the patched
renderer from `riscv64/vendor/` (through the submodule's gitignored
`.cargo/config.toml`, so the submodule itself is left unchanged).

Binaries land in `target/riscv64gc-unknown-linux-gnu/release/`. Install all
three binaries side by side, since the app spawns `kopuzd` from its own
directory:

```sh
sudo mkdir -p /opt/kopuz && sudo cp kopuz kopuzd kopuzctl /opt/kopuz/
```

## Source changes for riscv64

| Change | Why |
|---|---|
| `daemon/server`: a `no_v8` cfg (Android and riscv64) drops `deno_core` and `rustypipe-botguard` | V8 has no riscv64 build. YouTube signature deciphering uses the existing subprocess JS engine, so `node`, `deno`, `bun` or `qjs` must be on `PATH`. PoToken minting is unavailable, as on Android. |
| `ytmusic/decipher`: the subprocess engine defines `location` | The solver's own `location` write is renamed for every engine, and current players read `location.hostname`; without it the signed-in decipher failed and fell back to the plain stream. |
| `riscv64/vendor/gpui-pre-wgpu`: branchless `hsla_to_rgba` in `shaders.wgsl` | PowerVR's GLES compiler (DDK 1.19) fails the quads vertex shader: the nested if/else, inlined once per colour, exceeds its limits. The branchless form is equivalent. |
| `riscv64/vendor/gpui-pre-wgpu`: `Rgba8Unorm` colour atlas on every GL backend, not just WebGL | wgpu-hal uploads GL `Bgra8Unorm` as `RGBA8` + `GL_BGRA`, which the PowerVR driver rejects; cover art showed uninitialised memory. |

## Notes for the VisionFive 2

- The IMG Vulkan driver exposes Wayland and XCB surface extensions, but its ICD
  doesn't export `vkGetPhysicalDeviceSurfaceSupportKHR` and the device has no
  `VK_KHR_swapchain`. wgpu therefore can't present with Vulkan and falls back to GLES.
- Build scripts use `zig ar`, because macOS `ar` writes archives that lld can't
  index. When that happens the linker silently falls back to sysroot libraries.
