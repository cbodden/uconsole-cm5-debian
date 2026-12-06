#!/usr/bin/env bash
# Downloads linux-<version>.tar.xz from kernel.org, checks it against kernel.org's sha256sums.asc,
# and unpacks a pristine tree to $SRC/linux-<version>.
# Usage: scripts/fetch-kernel.sh 7.3.8    (then: KVER=7.3.8 scripts/build-kernel.sh)
source "$(dirname "$0")/env.sh"
V="${1:?usage: fetch-kernel.sh <version, e.g. 7.3.8>}"
MAJOR="${V%%.*}"
BASE="https://cdn.kernel.org/pub/linux/kernel/v$MAJOR.x"
T="$SRC/linux-$V.tar.xz"
mkdir -p "$SRC"
if [ ! -f "$T" ]; then
	curl -fL --retry 3 -o "$T.part" "$BASE/linux-$V.tar.xz"
	mv "$T.part" "$T"
fi
WANT="$(curl -fsS "$BASE/sha256sums.asc" | awk -v f="linux-$V.tar.xz" '$2 == f {print $1}')"
[ -n "$WANT" ] || { echo "FATAL: linux-$V.tar.xz not listed in $BASE/sha256sums.asc"; exit 1; }
GOT="$(sha256sum "$T" | cut -d' ' -f1)"
[ "$WANT" = "$GOT" ] || { echo "FATAL: sha256 mismatch for $T (want $WANT, got $GOT)"; rm -f "$T"; exit 1; }
echo "sha256 OK: $GOT"
if [ -d "$SRC/linux-$V" ]; then
	echo "$SRC/linux-$V already exists; remove it for a pristine tree"
else
	tar -xf "$T" -C "$SRC"
	echo "unpacked $SRC/linux-$V"
fi
