#!/usr/bin/env bash
# Copy a cross-compilation sysroot from a riscv64 Debian machine.
# Usage: riscv64/sysroot.sh user@board [dest]   (default dest: riscv64/sysroot)
set -euo pipefail
HOST=$1; DEST=${2:-$(dirname "$0")/sysroot}
ssh "$HOST" 'sudo apt-get install -y libasound2-dev libfontconfig-dev libfreetype-dev libxkbcommon-dev libxkbcommon-x11-dev libwayland-dev libssl-dev libx11-xcb-dev libxcb1-dev libvulkan-dev libopus-dev libdbus-1-dev >/dev/null'
mkdir -p "$DEST"
ssh "$HOST" 'tar -C / -cf - usr/include usr/lib/riscv64-linux-gnu usr/share/pkgconfig usr/lib/pkgconfig 2>/dev/null --exclude=usr/lib/riscv64-linux-gnu/dri --exclude="usr/lib/riscv64-linux-gnu/libLLVM*" --exclude=usr/lib/riscv64-linux-gnu/gconv' | tar -xf - -C "$DEST"
ln -sfn usr/lib "$DEST/lib"
# The distro SQLite is too old (no unhex()); kopuzd bundles its own and must not link this one.
rm -f "$DEST"/usr/lib/riscv64-linux-gnu/libsqlite3.*
# Absolute symlinks would point into the build host's root.
python3 - "$DEST" <<'PY'
import os, sys
root = os.path.abspath(sys.argv[1])
for d, _, fs in os.walk(root):
    for f in fs:
        p = os.path.join(d, f)
        if os.path.islink(p) and os.readlink(p).startswith("/"):
            t = root + os.readlink(p); os.unlink(p); os.symlink(os.path.relpath(t, d), p)
PY
echo "sysroot ready: $DEST"
