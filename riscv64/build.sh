#!/bin/bash
# Cross-compile Kopuz (kopuz GUI, kopuzd daemon, kopuzctl) for the VisionFive 2 (riscv64, glibc 2.36).
set -e
# zig ar: macOS ar writes archives lld can't index, and the linker then silently falls back to sysroot libs.
TOOLS=$(mktemp -d)
printf '#!/bin/sh\nexec zig ar "$@"\n' > "$TOOLS/zig-ar"; printf '#!/bin/sh\nexec zig ranlib "$@"\n' > "$TOOLS/zig-ranlib"
chmod +x "$TOOLS"/*; ZIGAR=$TOOLS/zig-ar; ZIGRANLIB=$TOOLS/zig-ranlib
SR=${SYSROOT:-$(cd "$(dirname "$0")" && pwd)/sysroot}
T=riscv64gc-unknown-linux-gnu
LIBDIR=$SR/usr/lib/riscv64-linux-gnu
export PKG_CONFIG_ALLOW_CROSS=1 PKG_CONFIG_SYSROOT_DIR=$SR
export PKG_CONFIG_LIBDIR=$LIBDIR/pkgconfig:$SR/usr/share/pkgconfig
# zig's own glibc headers win; the board's sysroot is only a fallback for library headers.
export CFLAGS_riscv64gc_unknown_linux_gnu="-idirafter $SR/usr/include -idirafter $SR/usr/include/riscv64-linux-gnu"
export CXXFLAGS_riscv64gc_unknown_linux_gnu="$CFLAGS_riscv64gc_unknown_linux_gnu"
export CARGO_TARGET_RISCV64GC_UNKNOWN_LINUX_GNU_RUSTFLAGS="-L native=$LIBDIR -C link-arg=-Wl,-rpath-link,$LIBDIR"
export OPENSSL_DIR=$SR/usr OPENSSL_LIB_DIR=$LIBDIR OPENSSL_INCLUDE_DIR=$SR/usr/include
export CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP=false
export AR_riscv64gc_unknown_linux_gnu=$ZIGAR RANLIB_riscv64gc_unknown_linux_gnu=$ZIGRANLIB
export AR=$ZIGAR RANLIB=$ZIGRANLIB
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$(cd "$(dirname "$0")/.." && pwd)/target}
cd "$(dirname "$0")/.."
rustup target add $T >/dev/null 2>&1 || true
cargo zigbuild --release --target $T.2.36 -p kopuz -p kopuz-kopuzd -p kopuz-ctl "$@"
