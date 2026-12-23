#!/usr/bin/env bash
# Downloads and unpacks the Bootlin aarch64 glibc toolchain the images are built with, into $TOOLCHAIN.
# Bootlin publishes no checksum next to the tarball, so the sha256 is pinned here: it is the copy that
# built every released image and kernel (7.3.6, 7.3.8).
source "$(dirname "$0")/env.sh"
NAME="aarch64--glibc--stable-2026.08-1"
SHA="0213efac9b5577f20d58de9431960a191347ffc2257b27ffe7250522bf1f7867"
URL="https://toolchains.bootlin.com/downloads/releases/toolchains/aarch64/tarballs/$NAME.tar.xz"
if [ -x "$TOOLCHAIN/bin/aarch64-linux-gcc" ]; then
	echo "toolchain present: $TOOLCHAIN"; exit 0
fi
mkdir -p "$SRC"
T="$SRC/$NAME.tar.xz"
[ -f "$T" ] || curl -fL --retry 3 -o "$T" "$URL"
echo "$SHA  $T" | sha256sum -c -
tar -xf "$T" -C "$SRC"
[ -x "$TOOLCHAIN/bin/aarch64-linux-gcc" ] || { echo "FATAL: $TOOLCHAIN/bin/aarch64-linux-gcc missing after unpack"; exit 1; }
echo "unpacked $TOOLCHAIN"
