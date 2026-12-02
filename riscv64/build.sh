#!/bin/bash
# Cross-compile Kopuz (kopuz GUI, kopuzd daemon, kopuzctl) for the VisionFive 2 (riscv64, glibc 2.36).
set -e
# zig ar: macOS ar writes archives lld can't index, and the linker then silently falls back to sysroot libs.
TOOLS=$(mktemp -d)
printf '#!/bin/sh\nexec zig ar "$@"\n' > "$TOOLS/zig-ar"; printf '#!/bin/sh\nexec zig ranlib "$@"\n' > "$TOOLS/zig-ranlib"
chmod +x "$TOOLS"/*; ZIGAR=$TOOLS/zig-ar; ZIGRANLIB=$TOOLS/zig-ranlib
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
SR=${SYSROOT:-$HERE/sysroot}
T=riscv64gc-unknown-linux-gnu
LIBDIR=$SR/usr/lib/riscv64-linux-gnu
# -L $LIBDIR comes before the bundled SQLite's own dir, so a distro libsqlite3 there would be linked instead:
# Debian's 3.40 has no unhex(), and kopuzd then fails a migration on an existing library.
if ls "$LIBDIR"/libsqlite3.* >/dev/null 2>&1; then
  echo "build.sh: remove $LIBDIR/libsqlite3.* (riscv64/sysroot.sh does); kopuzd must link its bundled SQLite" >&2
  exit 1
fi
export PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_SYSROOT_DIR=$SR
export PKG_CONFIG_LIBDIR=$LIBDIR/pkgconfig:$SR/usr/share/pkgconfig
# zig's own glibc headers win; the board's sysroot is only a fallback for library headers.
export CFLAGS_riscv64gc_unknown_linux_gnu="-idirafter $SR/usr/include -idirafter $SR/usr/include/riscv64-linux-gnu"
export CXXFLAGS_riscv64gc_unknown_linux_gnu="$CFLAGS_riscv64gc_unknown_linux_gnu"
# No -rpath-link: zig's linker driver rejects it (0.13 to 0.15), and lld doesn't need it.
export CARGO_TARGET_RISCV64GC_UNKNOWN_LINUX_GNU_RUSTFLAGS="-L native=$LIBDIR"
export OPENSSL_DIR=$SR/usr OPENSSL_LIB_DIR=$LIBDIR OPENSSL_INCLUDE_DIR=$SR/usr/include
export CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP=false
export AR_riscv64gc_unknown_linux_gnu=$ZIGAR RANLIB_riscv64gc_unknown_linux_gnu=$ZIGRANLIB
export AR=$ZIGAR RANLIB=$ZIGRANLIB
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$ROOT/target}

# The daemon and kopuzctl, from this workspace.
cd "$ROOT"
rustup target add $T >/dev/null 2>&1 || true
cargo zigbuild --release --target $T.2.36 -p kopuz-kopuzd -p kopuz-ctl "$@"

# The GPUI app is the apps/kopuz submodule, a workspace of its own: build it against this checkout
# (use-kopuz.sh writes its gitignored .cargo/config.toml) with the PowerVR-patched renderer from riscv64/vendor.
cd "$ROOT/apps/kopuz"
# Pointing the contract crates at this checkout rewrites the submodule's lockfile; put it back afterwards.
cp Cargo.lock "$TOOLS/app.Cargo.lock"
trap 'cp "$TOOLS/app.Cargo.lock" "$ROOT/apps/kopuz/Cargo.lock"' EXIT
scripts/use-kopuz.sh "$ROOT"
printf '\n[patch.crates-io]\ngpui-pre-wgpu = { path = "%s" }\n' "$HERE/vendor/gpui-pre-wgpu" >> .cargo/config.toml
cargo zigbuild --release --target $T.2.36 -p kopuz "$@"
