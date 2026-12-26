#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Termux Android + Gradle + Flutter Setup Script (aarch64 only)
# Repository: https://github.com/yashmodi6/termux-android-dev

REPO="yashmodi6/termux-android-dev"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
TMPDIR="${TMPDIR:-$PREFIX/tmp}"

INSTALL_SDK=false
INSTALL_NDK=false
INSTALL_CMAKE=false
INSTALL_FLUTTER=false
SELECTIVE=false
FORCE=false

SDK_TAG="${SDK_TAG:-}"
NDK_TAG="${NDK_TAG:-}"
CMAKE_TAG="${CMAKE_TAG:-}"
FLUTTER_TAG="${FLUTTER_TAG:-}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

log()  { echo -e "${CYAN}[*]${RESET} $*"; }
ok()   { echo -e "${GREEN}[✓]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
die()  { echo -e "${RED}[✗]${RESET} $*" >&2; exit 1; }

usage() {
    cat <<EOF
Usage: bash setup.sh [options]

By default (no flags), installs all components at their latest release.
Pass component flags to install only what you need (optionally pinned with =<version>):

  --sdk[=<ver>]       Install Android SDK (e.g. --sdk or --sdk=37.0.0)
  --ndk[=<ver>]       Install Android NDK (e.g. --ndk or --ndk=r30)
  --cmake[=<ver>]     Install Android CMake (e.g. --cmake or --cmake=4.1.2)
  --flutter[=<ver>]   Install Flutter SDK (e.g. --flutter or --flutter=3.51.0-0.2.pre)
  --force             Re-download and reinstall even if the same tag is installed
  -h, --help          Show this help message
EOF
}

normalize_tag() {
    local prefix="$1" val="$2"
    case "$val" in
        "${prefix}"*) echo "$val" ;;
        *)            echo "${prefix}${val}" ;;
    esac
}

while [ $# -gt 0 ]; do
    case "$1" in
        --sdk)         INSTALL_SDK=true; SELECTIVE=true; shift ;;
        --sdk=*)       INSTALL_SDK=true; SELECTIVE=true; SDK_TAG="$(normalize_tag "sdk-" "${1#*=}")"; shift ;;
        --ndk)         INSTALL_NDK=true; SELECTIVE=true; shift ;;
        --ndk=*)       INSTALL_NDK=true; SELECTIVE=true; NDK_TAG="$(normalize_tag "ndk-" "${1#*=}")"; shift ;;
        --cmake)       INSTALL_CMAKE=true; SELECTIVE=true; shift ;;
        --cmake=*)     INSTALL_CMAKE=true; SELECTIVE=true; CMAKE_TAG="$(normalize_tag "cmake-" "${1#*=}")"; shift ;;
        --flutter)     INSTALL_FLUTTER=true; SELECTIVE=true; shift ;;
        --flutter=*)   INSTALL_FLUTTER=true; SELECTIVE=true; FLUTTER_TAG="$(normalize_tag "flutter-" "${1#*=}")"; shift ;;
        --force)       FORCE=true; shift ;;
        -h|--help)     usage; exit 0 ;;
        *)             die "Unknown option: $1" ;;
    esac
done

if [ "$SELECTIVE" = false ]; then
    INSTALL_SDK=true
    INSTALL_NDK=true
    INSTALL_CMAKE=true
    INSTALL_FLUTTER=true
fi

ARCH="$(uname -m)"
if [ "$ARCH" != "aarch64" ]; then
    die "Unsupported architecture: $ARCH (this toolchain supports aarch64 only)"
fi

if [ ! -d "$PREFIX" ]; then
    die "Termux PREFIX not found at $PREFIX"
fi

mkdir -p "$TMPDIR" "$PREFIX/opt" "$PREFIX/bin"

log "Installing Termux prerequisites via pkg..."
pkg update -y
pkg install -y openjdk-21 gradle git curl axel xz-utils termux-tools which

# Resolve latest release tag starting with a given prefix (e.g. "sdk-", "ndk-", "cmake-", "flutter-")
resolve_tag() {
    local prefix="$1"
    local tag
    tag="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases?per_page=30" \
        | grep -oE "\"tag_name\": \"${prefix}[^\"]+\"" \
        | head -n1 \
        | cut -d'"' -f4 || true)"
    [ -n "$tag" ] || die "Could not find a release tag starting with '${prefix}' in ${REPO}. Run the GitHub Actions build workflows first or pass --${prefix%-}tag."
    echo "$tag"
}

download_and_verify() {
    local url="$1"
    local out="$2"
    local sha_url="$3"

    log "Downloading $(basename "$out")..."
    rm -f "$out" "${out}.st"
    axel -n 8 -o "$out" "$url" || curl -fL -o "$out" "$url" || die "Download failed: $url"

    if curl -fsSL "$sha_url" -o "${out}.sha256" 2>/dev/null; then
        local expected
        expected="$(awk '{print $1}' "${out}.sha256" | head -n1)"
        if [ -n "$expected" ]; then
            printf '%s  %s\n' "$expected" "$out" | sha256sum -c - >/dev/null || die "SHA-256 mismatch for $out"
            ok "SHA-256 verified"
        fi
        rm -f "${out}.sha256"
    else
        warn "No .sha256 asset found at $sha_url; skipping checksum verification"
    fi
}

is_up_to_date() {
    local dir="$1" tag="$2"
    [ "$FORCE" = false ] && [ -d "$dir" ] && [ -f "$dir/.release-tag" ] && [ "$(cat "$dir/.release-tag")" = "$tag" ]
}

# 1. Android SDK
if [ "$INSTALL_SDK" = true ]; then
    [ -n "$SDK_TAG" ] || SDK_TAG="$(resolve_tag "sdk-")"
    SDK_DIR="$PREFIX/opt/android-sdk"
    if is_up_to_date "$SDK_DIR" "$SDK_TAG"; then
        ok "Android SDK ($SDK_TAG) already installed, skipping"
    else
        SDK_URL="https://github.com/${REPO}/releases/download/${SDK_TAG}/${SDK_TAG}-aarch64.tar.xz"
        SDK_ARCHIVE="$TMPDIR/android-sdk.tar.xz"

        download_and_verify "$SDK_URL" "$SDK_ARCHIVE" "${SDK_URL}.sha256"
        log "Extracting Android SDK ($SDK_TAG)..."
        rm -rf "$SDK_DIR"
        mkdir -p "$SDK_DIR"
        tar -xJf "$SDK_ARCHIVE" -C "$SDK_DIR" --strip-components=1
        rm -f "$SDK_ARCHIVE"

        if [ -d "$SDK_DIR/cmdline-tools/bin" ]; then
            mkdir -p "$SDK_DIR/cmdline-tools/latest"
            for f in "$SDK_DIR"/cmdline-tools/*; do
                [ "$(basename "$f")" = "latest" ] || mv "$f" "$SDK_DIR/cmdline-tools/latest/"
            done
        fi

        if [ -d "$SDK_DIR/cmdline-tools/latest/bin" ]; then
            termux-fix-shebang "$SDK_DIR"/cmdline-tools/latest/bin/*
            ln -sf "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager" "$PREFIX/bin/sdkmanager"
        fi
        if [ -x "$SDK_DIR/platform-tools/adb" ]; then
            ln -sf "$SDK_DIR/platform-tools/adb" "$PREFIX/bin/adb"
        fi
        echo "$SDK_TAG" > "$SDK_DIR/.release-tag"
        ok "Android SDK installed at $SDK_DIR"
    fi
fi

# 2. Android NDK
if [ "$INSTALL_NDK" = true ]; then
    [ -n "$NDK_TAG" ] || NDK_TAG="$(resolve_tag "ndk-")"
    NDK_DIR="$PREFIX/opt/android-ndk"
    if is_up_to_date "$NDK_DIR" "$NDK_TAG"; then
        ok "Android NDK ($NDK_TAG) already installed, skipping"
    else
        NDK_URL="https://github.com/${REPO}/releases/download/${NDK_TAG}/${NDK_TAG}-aarch64.tar.xz"
        NDK_ARCHIVE="$TMPDIR/android-ndk.tar.xz"

        download_and_verify "$NDK_URL" "$NDK_ARCHIVE" "${NDK_URL}.sha256"
        log "Extracting Android NDK ($NDK_TAG)..."
        rm -rf "$NDK_DIR"
        mkdir -p "$NDK_DIR"
        tar -xJf "$NDK_ARCHIVE" -C "$NDK_DIR" --strip-components=1
        rm -f "$NDK_ARCHIVE"
        echo "$NDK_TAG" > "$NDK_DIR/.release-tag"
        ok "Android NDK installed at $NDK_DIR"
    fi
fi

# 3. Android CMake
if [ "$INSTALL_CMAKE" = true ]; then
    [ -n "$CMAKE_TAG" ] || CMAKE_TAG="$(resolve_tag "cmake-")"
    CMAKE_VER="${CMAKE_TAG#cmake-}"
    CMAKE_ROOT="$PREFIX/opt/android-cmake"
    CMAKE_DIR="$CMAKE_ROOT/$CMAKE_VER"
    if is_up_to_date "$CMAKE_DIR" "$CMAKE_TAG"; then
        ok "Android CMake ($CMAKE_TAG) already installed, skipping"
    else
        CMAKE_URL="https://github.com/${REPO}/releases/download/${CMAKE_TAG}/${CMAKE_TAG}-aarch64.tar.xz"
        CMAKE_ARCHIVE="$TMPDIR/android-cmake.tar.xz"

        download_and_verify "$CMAKE_URL" "$CMAKE_ARCHIVE" "${CMAKE_URL}.sha256"
        log "Extracting Android CMake ($CMAKE_VER)..."
        rm -rf "$CMAKE_DIR"
        mkdir -p "$CMAKE_ROOT"
        tar -xJf "$CMAKE_ARCHIVE" -C "$CMAKE_ROOT"
        rm -f "$CMAKE_ARCHIVE"
        echo "$CMAKE_TAG" > "$CMAKE_DIR/.release-tag"
        ok "Android CMake installed at $CMAKE_DIR"
    fi
fi

# 4. Flutter SDK
if [ "$INSTALL_FLUTTER" = true ]; then
    [ -n "$FLUTTER_TAG" ] || FLUTTER_TAG="$(resolve_tag "flutter-")"
    FLUTTER_VER="${FLUTTER_TAG#flutter-}"
    FLUTTER_DIR="$PREFIX/opt/flutter"
    if is_up_to_date "$FLUTTER_DIR" "$FLUTTER_TAG"; then
        ok "Flutter ($FLUTTER_TAG) already installed, skipping"
    else
        FLUTTER_URL="https://github.com/${REPO}/releases/download/${FLUTTER_TAG}/${FLUTTER_TAG}-aarch64.tar.xz"
        FLUTTER_ARCHIVE="$TMPDIR/flutter.tar.xz"

        download_and_verify "$FLUTTER_URL" "$FLUTTER_ARCHIVE" "${FLUTTER_URL}.sha256"

        log "Extracting Flutter SDK..."
        rm -rf "$FLUTTER_DIR"
        tar -xJf "$FLUTTER_ARCHIVE" -C "$PREFIX/opt"
        rm -f "$FLUTTER_ARCHIVE"

        ln -sf "$FLUTTER_DIR/bin/flutter" "$PREFIX/bin/flutter"
        ln -sf "$FLUTTER_DIR/bin/dart" "$PREFIX/bin/dart"
        chmod -R 755 "$FLUTTER_DIR/bin"

        if [ -d "$PREFIX/opt/android-sdk" ]; then
            "$PREFIX/bin/flutter" config --android-sdk "$PREFIX/opt/android-sdk" || true
        fi
        echo "$FLUTTER_TAG" > "$FLUTTER_DIR/.release-tag"
        ok "Flutter installed at $FLUTTER_DIR"
    fi
fi

# 5. Global Gradle configuration (~/.gradle/init.d & ~/.gradle/gradle.properties)
log "Configuring Gradle globally..."
mkdir -p "$HOME/.gradle/init.d"
INIT_URL="https://raw.githubusercontent.com/${REPO}/main/gradle/termux-android.gradle"
if [ -f "$(dirname "$0")/gradle/termux-android.gradle" ]; then
    cp "$(dirname "$0")/gradle/termux-android.gradle" "$HOME/.gradle/init.d/termux-android.gradle"
else
    curl -fsSL "$INIT_URL" -o "$HOME/.gradle/init.d/termux-android.gradle"
fi

AAPT2_BIN="$(ls -d "$PREFIX/opt/android-sdk/build-tools"/*/aapt2 2>/dev/null | sort -V | tail -n1 || true)"
if [ -n "$AAPT2_BIN" ]; then
    grep -v "^android\.aapt2FromMavenOverride=" "$HOME/.gradle/gradle.properties" > "$HOME/.gradle/gradle.properties.tmp" 2>/dev/null || true
    echo "android.aapt2FromMavenOverride=$AAPT2_BIN" >> "$HOME/.gradle/gradle.properties.tmp"
    mv "$HOME/.gradle/gradle.properties.tmp" "$HOME/.gradle/gradle.properties"
fi
ok "Gradle configured"

echo
echo -e "${BOLD}${GREEN}Setup complete!${RESET}"
echo -e "Next steps:"
[ "$INSTALL_SDK" = true ] && echo -e "  export ANDROID_HOME=\"\$PREFIX/opt/android-sdk\""
[ "$INSTALL_SDK" = true ] && echo -e "  sdkmanager --licenses && sdkmanager \"platforms;android-36\""
[ "$INSTALL_FLUTTER" = true ] && echo -e "  flutter doctor -v"
echo -e "  java -version && gradle --version"
