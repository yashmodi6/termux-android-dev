#!/usr/bin/env bash
# Splice the built tools into Google's platform-tools of the sources' revision
# and the newest build-tools of its major, then archive (.7z on windows).
# Env: TARGET, PLATFORM, BUILT_BIN, PLATFORM_TOOLS_VERSION, BUILD_TOOLS_VERSION,
# CMDLINE_TOOLS_URL, ROOTDIR, DEST.
set -Eeuo pipefail
# set -e exits without a word; say which command stopped the run.
trap 'echo "make-sdk.sh:$LINENO: \"$BASH_COMMAND\" exited $?" >&2' ERR

ROOTDIR="${ROOTDIR:-$PWD}"
: "${TARGET:?set TARGET}"
PLATFORM="${PLATFORM:-linux}"
OUT="${OUT:-$ROOTDIR/out}"
BUILT_BIN="${BUILT_BIN:-$OUT/bin-$TARGET}"
PLATFORM_TOOLS_VERSION="${PLATFORM_TOOLS_VERSION:-}"
BUILD_TOOLS_VERSION="${BUILD_TOOLS_VERSION:-}"
CMDLINE_TOOLS_URL="${CMDLINE_TOOLS_URL:-https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip}"
DEST="${DEST:-$ROOTDIR}"
cd "$ROOTDIR"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

# Re-run aria2c on any failure so transient GitHub 5xx recover (older aria2 lacks
# --retry-on-unknown). Args pass through, e.g. fetch --dir=. -o f.zip URL.
fetch() {
  local i=0
  until aria2c --console-log-level=error --check-certificate=false \
               --max-tries=5 --retry-wait=2 --connect-timeout=15 \
               --allow-overwrite=true --auto-file-renaming=false "$@"; do
    i=$((i + 1)); [ "$i" -ge 5 ] && { echo "fetch: giving up after $i attempts" >&2; return 1; }
    echo "fetch: aria2c failed, retry $i/5 in 2s..." >&2; sleep 2
  done
}

# Unpack ARCHIVE into DEST, picking the tool from the extension.
unpack() {
  case "$1" in
    *.tar.gz|*.tgz) tar -xzf "$1" -C "$2" ;;
    *.tar.xz)       tar -xJf "$1" -C "$2" ;;
    *.tar.bz2)      tar -xjf "$1" -C "$2" ;;
    *.zip)          unzip -qq -o "$1" -d "$2" ;;
    *) echo "unpack: don't know how to unpack $1" >&2; return 1 ;;
  esac
}

# Download URL to ARCHIVE and unpack it into DEST (default: .). aria2c can't
# spot a truncated chunked download (it exits 0), and unpacking is the only
# integrity check, so the retry wraps both. Usage: fetch_unpack URL ARCHIVE [DEST]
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

[ -d "$BUILT_BIN" ] || { echo "built binaries not found at $BUILT_BIN" >&2; exit 1; }

REPO_OS_OVERRIDE=linux
PT_OS=linux
export REPO_OS_OVERRIDE

# The platform-tools revision the sources declare: what adb/fastboot --version
# report, and the official package the tools go into.
PT_TEMPLATE="$ROOTDIR/src/development/sdk/plat_tools_source.prop_template"
if [ -z "$PLATFORM_TOOLS_VERSION" ] && [ -f "$PT_TEMPLATE" ]; then
  PLATFORM_TOOLS_VERSION="$(sed -n 's/^Pkg\.Revision=//p' "$PT_TEMPLATE" | tr -d '\r')"
fi

SHIP_CMDLINE_TOOLS_URL="${SHIP_CMDLINE_TOOLS_URL:-$CMDLINE_TOOLS_URL}"

# --- fetch the official SDK (build-tools + platform-tools) -------------------
HOST_SDK="$ROOTDIR/android-sdk"
SDKMANAGER="$HOST_SDK/cmdline-tools/bin/sdkmanager"
rm -rf "$HOST_SDK"; mkdir -p "$HOST_SDK"
fetch_unpack "$CMDLINE_TOOLS_URL" "$HOST_SDK/commandlinetools.zip" "$HOST_SDK"
# Bounded "y" stream, not `yes`: under pipefail `yes` takes SIGPIPE (141) when
# sdkmanager closes stdin, aborting the script.
printf 'y\n%.0s' {1..100} | "$SDKMANAGER" --sdk_root="$HOST_SDK" --licenses

# platform-tools: Google keeps every released revision's zip, while sdkmanager
# only offers the latest. Revisions that never shipped (or a tag without the
# template) get the latest.
PT_URL=""
for os_name in $PT_OS; do
  url="https://dl.google.com/android/repository/platform-tools_r${PLATFORM_TOOLS_VERSION}-${os_name}.zip"
  if [ -n "$PLATFORM_TOOLS_VERSION" ] \
     && aria2c --dry-run=true --console-log-level=error --max-tries=3 "$url" >/dev/null 2>&1; then
    PT_URL="$url"; break
  fi
done
if [ -n "$PT_URL" ]; then
  PT_LATEST=""; PT_DESC="$PLATFORM_TOOLS_VERSION"
else
  log "No official platform-tools ${PLATFORM_TOOLS_VERSION:-(unknown)} for $PT_OS; using the latest"
  PT_LATEST=platform-tools; PT_DESC=latest
fi

# build-tools: sdkmanager lists them all. Take the newest stable one of the
# platform-tools major (same AOSP generation as the aapt2/aidl/dexdump built
# here), else the newest stable overall.
if [ -z "$BUILD_TOOLS_VERSION" ]; then
  BT_AVAIL="$("$SDKMANAGER" --sdk_root="$HOST_SDK" --list 2>/dev/null \
    | sed -n 's/^ *build-tools;\([0-9][0-9.]*\) .*/\1/p' | sort -uV)"
  BUILD_TOOLS_VERSION="$(printf '%s\n' "$BT_AVAIL" | grep "^${PLATFORM_TOOLS_VERSION%%.*}\." | tail -n1 || true)"
  [ -n "$BUILD_TOOLS_VERSION" ] || BUILD_TOOLS_VERSION="$(printf '%s\n' "$BT_AVAIL" | tail -n1)"
fi
[ -n "$BUILD_TOOLS_VERSION" ] || { echo "no build-tools revision to install" >&2; exit 1; }

log "Setting up the official SDK: build-tools $BUILD_TOOLS_VERSION, platform-tools $PT_DESC"
# A download cut short leaves sdkmanager an unreadable zip ("unknown archive");
# try again a few times.
for n in 1 2 3 4; do
  "$SDKMANAGER" --sdk_root="$HOST_SDK" "build-tools;$BUILD_TOOLS_VERSION" $PT_LATEST && break
  [ "$n" = 4 ] && exit 1
  log "sdkmanager failed; retry $n/3"
  sleep $((n * 15))
done
[ -n "$PT_LATEST" ] || fetch_unpack "$PT_URL" "$HOST_SDK/platform-tools.zip" "$HOST_SDK"

# --- splice our ELF host tools over the official ones -----------------------
log "Splicing custom host tools into the SDK"
splice() {
  local dir="$1"
  find "$dir" -type f | while IFS= read -r file; do
    bname="$(basename "$file")"
    if [ -f "$BUILT_BIN/$bname" ] && file "$file" | grep -qE 'ELF|Mach-O|PE32'; then
      echo "Replacing $bname"
      cp "$BUILT_BIN/$bname" "$file"
    fi
  done
}
BT="$HOST_SDK/build-tools/$BUILD_TOOLS_VERSION"
splice "$BT"
# Every build-tools release has all the build-tools we build, so the rest are
# platform-tools: install them even where the (latest) zip no longer has them.
for f in "$BUILT_BIN"/*; do
  bname="$(basename "$f")"
  [ -f "$f" ] && [ ! -e "$BT/$bname" ] || continue
  echo "Installing $bname"
  cp "$f" "$HOST_SDK/platform-tools/$bname"
done

# --- prune host-only leftovers ----------------------------------------------
# lld-bin holds the real linker behind the lld wrapper (dropped below). The
# renderscript/ dirs are only headers and device libraries, and AGP checks
# that they exist, so they stay.
rm -rf "$BT/lib64" "$HOST_SDK/platform-tools/lib64" "$BT/lld-bin"

# --- official binaries we did not rebuild -----------------------------------
# Anything native still at the top of either package is Google's own x86-64
# build; ship ours or nothing. AGP checks BuildToolInfo for build-tools, so
# leave a text placeholder there.
drop_unreplaced() {
  find "$1" -maxdepth 1 -type f | while IFS= read -r file; do
    [ -f "$BUILT_BIN/$(basename "$file")" ] && continue
    if file "$file" | grep -qE 'ELF'; then
      if [ "${2:-}" = placeholder ]; then
        echo "Replacing $(basename "$file") with a placeholder: official build, not rebuilt for $TARGET"
        printf '%s\n' "This placeholder substitutes for an official $(basename "$file") that was not rebuilt for $TARGET." \
          "It keeps Android Gradle Plugin's build-tools integrity check passing; the tool itself is unavailable." > "$file"
      else
        echo "Dropping $(basename "$file"): official build, not rebuilt for $TARGET"
        rm -f "$file"
      fi
    fi
  done
}
drop_unreplaced "$BT" placeholder
drop_unreplaced "$HOST_SDK/platform-tools"
if [ -f "$BT/lld" ] && ! file "$BT/lld" | grep -qE 'ELF' && grep -q 'lld-bin/lld' "$BT/lld"; then
  echo "Replacing lld with a placeholder: wraps lld-bin, not rebuilt for $TARGET"
  printf '%s\n' "This placeholder substitutes for an official lld that was not rebuilt for $TARGET." \
    "It keeps Android Gradle Plugin's build-tools integrity check passing; the tool itself is unavailable." > "$BT/lld"
fi

# --- convert the bash launcher scripts to POSIX sh --------------------------
sed -i -e '1s|^#!.*bash|#!/bin/sh|' \
       -e 's/^declare -a javaOpts=()/javaOpts=""/' \
       -e 's/javaOpts+=("-\${opt}")/javaOpts="\$javaOpts -\${opt}"/' \
       -e 's/javaOpts+=("\${defaultMx}")/javaOpts="\$javaOpts \${defaultMx}"/' \
       -e 's|"\${javaOpts\[@\]}"|$javaOpts|' "$BT/d8"
sed -i '1s|^#!.*bash|#!/bin/sh|' "$BT/apksigner"

# --- swap linux build scaffolding for OS-matching cmdline-tools -------------
# Replace the linux cmdline-tools we drove sdkmanager with by the $PLATFORM copy,
# so the archive isn't a mix (.temp is scaffolding too). On linux the URLs match,
# so keep what we downloaded.
rm -rf "$HOST_SDK/.temp"
if [ "$SHIP_CMDLINE_TOOLS_URL" != "$CMDLINE_TOOLS_URL" ]; then
  rm -rf "$HOST_SDK/cmdline-tools"
  ( cd "$HOST_SDK"
    fetch_unpack "$SHIP_CMDLINE_TOOLS_URL" "$PWD/cmdline-tools.zip" )
fi
# sdkmanager and apkanalyzer locate the SDK root only from cmdline-tools/latest/.
if [ -d "$HOST_SDK/cmdline-tools/bin" ]; then
  mv "$HOST_SDK/cmdline-tools" "$HOST_SDK/cmdline-tools.l"
  mkdir -p "$HOST_SDK/cmdline-tools"
  mv "$HOST_SDK/cmdline-tools.l" "$HOST_SDK/cmdline-tools/latest"
fi

mkdir -p "$DEST"
ARCHIVE="$DEST/android-sdk-$TARGET.tar.xz"
log "Archiving -> $ARCHIVE"
tar -cf - -C "$ROOTDIR" android-sdk | xz -T0 -9e --lzma2=dict=256MiB > "$ARCHIVE"
log "Done -> $ARCHIVE"
