#!/usr/bin/env bash
# Cross-build static OpenSSL (default 3.6.3) for Android (aarch64-linux-android).
set -euo pipefail

ROOTDIR="${ROOTDIR:-$PWD}"
: "${TARGET:?set TARGET}" "${NDK_VERSION:?set NDK_VERSION}"
NDK_REVISION="${NDK_REVISION:-}"
EXTRAS_DIR="$ROOTDIR/extras"
cd "$ROOTDIR"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

unpack() {
  case "$1" in
    *.tar.gz|*.tgz) tar -xzf "$1" -C "$2" ;;
    *.tar.xz)       tar -xJf "$1" -C "$2" ;;
    *.tar.bz2)      tar -xjf "$1" -C "$2" ;;
    *.zip)          unzip -qq -o "$1" -d "$2" ;;
    *) echo "unpack: don't know how to unpack $1" >&2; return 1 ;;
  esac
}

fetch_unpack() {
  local url="$1" archive="$2" dest="${3:-.}" i=0
  mkdir -p "$dest"
  while :; do
    rm -f "$archive" "$archive.aria2"
    if fetch --dir="$(dirname "$archive")" -o "$(basename "$archive")" "$url" \
       && unpack "$archive" "$dest"; then
      rm -f "$archive"
      return 0
    fi
    i=$((i + 1))
    [ "$i" -ge 5 ] && { echo "fetch_unpack: $url still incomplete after $i attempts" >&2; return 1; }
    echo "fetch_unpack: $(basename "$archive") came down incomplete, retry $i/5 in $((5 * i))s..." >&2
    sleep $((5 * i))
  done
}

OPENSSL_VERSION="${OPENSSL_VERSION:-3.6.3}"
API="${ANDROID_PLATFORM:-24}"
NDK_NAME="android-ndk-r${NDK_VERSION}${NDK_REVISION}"
NDK_DIR="$ROOTDIR/$NDK_NAME"

if [ ! -d "$NDK_DIR" ]; then
  log "Downloading official NDK ($NDK_NAME)"
  fetch_unpack "https://dl.google.com/android/repository/${NDK_NAME}-linux.zip" "$ROOTDIR/ndk.zip" "$ROOTDIR"
fi

TC="$NDK_DIR/toolchains/llvm/prebuilt/linux-x86_64"
CC="$TC/bin/${TARGET}${API}-clang"
CXX="${CC}++"
AR="$TC/bin/llvm-ar"
RANLIB="$TC/bin/llvm-ranlib"
OPENSSL_TARGET="linux-aarch64"

log "Building OpenSSL ($TARGET -> $OPENSSL_TARGET)"
rm -rf "$EXTRAS_DIR" "$ROOTDIR/openssl"
fetch_unpack "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz" \
  /tmp/openssl.tar.gz "$ROOTDIR"
mv "$ROOTDIR/openssl-$OPENSSL_VERSION" "$ROOTDIR/openssl"
cd "$ROOTDIR/openssl"

sed -i '/^\s*shared_cflag\s*=>\s*"-fPIC",\s*$/d' Configurations/10-main.conf
patch -p1 < "$ROOTDIR/patches/openssl/android.patch"

CC="$CC" CXX="$CXX" AR="$AR" RANLIB="$RANLIB" \
  ./Configure "$OPENSSL_TARGET" no-shared no-async no-tests no-dso no-afalgeng \
    --prefix="$EXTRAS_DIR" --openssldir="/etc/ssl" --libdir=lib
make -j"$(nproc)" build_libs
make install_dev
log "Done -> $EXTRAS_DIR"
