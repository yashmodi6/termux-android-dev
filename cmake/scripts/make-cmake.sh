#!/usr/bin/env bash
# Package the cross-built CMake + Ninja install tree into one .tar.xz archive.
set -euo pipefail

ROOTDIR="${ROOTDIR:-$PWD}"
: "${TARGET:?set TARGET}" "${CMAKE_VERSION:?set CMAKE_VERSION}"
INSTALL_DIR="${INSTALL_DIR:-$ROOTDIR/install}"
DEST="${DEST:-$ROOTDIR}"
cd "$ROOTDIR"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

SRC="$INSTALL_DIR/$CMAKE_VERSION-$TARGET"
[ -d "$SRC" ] || { echo "install tree not found at $SRC" >&2; exit 1; }

STAGE="$ROOTDIR/$CMAKE_VERSION"
rm -rf "$STAGE"
mv "$SRC" "$STAGE"

mkdir -p "$DEST"
ARCHIVE="$DEST/cmake-$TARGET.tar.xz"
log "Archiving -> $ARCHIVE"
tar -cf - -C "$ROOTDIR" "$CMAKE_VERSION" | xz -T0 -9e --lzma2=dict=256MiB > "$ARCHIVE"
log "Done -> $ARCHIVE"
