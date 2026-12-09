#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Termux Android + Gradle + Flutter Setup Script (aarch64 only)
# Repository: https://github.com/yashmodi6/termux-android-dev

REPO="${TERMUX_ANDROID_REPO:-yashmodi6/termux-android-dev}"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
TMPDIR="${TMPDIR:-$PREFIX/tmp}"

INSTALL_SDK=true
INSTALL_NDK=true
INSTALL_CMAKE=true
INSTALL_FLUTTER=true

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

Options:
  --repo <owner/repo>     GitHub repo hosting releases (default: $REPO)
  --sdk-tag <tag>         Specific release tag for Android SDK (e.g. sdk-37.0.0)
  --ndk-tag <tag>         Specific release tag for Android NDK (e.g. ndk-r30)
  --cmake-tag <tag>       Specific release tag for CMake (e.g. cmake-4.1.2)
  --flutter-tag <tag>     Specific release tag for Flutter (e.g. flutter-3.51.0-0.2.pre)
  --no-ndk                Skip Android NDK installation
  --no-cmake              Skip Android CMake installation
  --no-flutter            Skip Flutter SDK installation
  -h, --help              Show this help message
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --repo)        REPO="$2"; shift 2 ;;
        --sdk-tag)     SDK_TAG="$2"; shift 2 ;;
        --ndk-tag)     NDK_TAG="$2"; shift 2 ;;
        --cmake-tag)   CMAKE_TAG="$2"; shift 2 ;;
        --flutter-tag) FLUTTER_TAG="$2"; shift 2 ;;
        --no-ndk)      INSTALL_NDK=false; shift ;;
        --no-cmake)    INSTALL_CMAKE=false; shift ;;
        --no-flutter)  INSTALL_FLUTTER=false; shift ;;
        -h|--help)     usage; exit 0 ;;
        *)             die "Unknown option: $1" ;;
    esac
done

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

# 1. Android SDK
if [ "$INSTALL_SDK" = true ]; then
    [ -n "$SDK_TAG" ] || SDK_TAG="$(resolve_tag "sdk-")"
    SDK_DIR="$PREFIX/opt/android-sdk"
    SDK_URL="https://github.com/${REPO}/releases/download/${SDK_TAG}/android-sdk-aarch64-linux-android.tar.xz"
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
    ok "Android SDK installed at $SDK_DIR"
fi

# 2. Android NDK
if [ "$INSTALL_NDK" = true ]; then
    [ -n "$NDK_TAG" ] || NDK_TAG="$(resolve_tag "ndk-")"
    NDK_DIR="$PREFIX/opt/android-ndk"
    NDK_URL="https://github.com/${REPO}/releases/download/${NDK_TAG}/android-${NDK_TAG}-aarch64-linux-android.tar.xz"
    NDK_ARCHIVE="$TMPDIR/android-ndk.tar.xz"

    download_and_verify "$NDK_URL" "$NDK_ARCHIVE" "${NDK_URL}.sha256"
    log "Extracting Android NDK ($NDK_TAG)..."
    rm -rf "$NDK_DIR"
    mkdir -p "$NDK_DIR"
    tar -xJf "$NDK_ARCHIVE" -C "$NDK_DIR" --strip-components=1
    rm -f "$NDK_ARCHIVE"
    ok "Android NDK installed at $NDK_DIR"
fi

# 3. Android CMake
if [ "$INSTALL_CMAKE" = true ]; then
    [ -n "$CMAKE_TAG" ] || CMAKE_TAG="$(resolve_tag "cmake-")"
    CMAKE_VER="${CMAKE_TAG#cmake-}"
    CMAKE_ROOT="$PREFIX/opt/android-cmake"
    CMAKE_DIR="$CMAKE_ROOT/$CMAKE_VER"
    CMAKE_URL="https://github.com/${REPO}/releases/download/${CMAKE_TAG}/cmake-aarch64-linux-android.tar.xz"
    CMAKE_ARCHIVE="$TMPDIR/android-cmake.tar.xz"

    download_and_verify "$CMAKE_URL" "$CMAKE_ARCHIVE" "${CMAKE_URL}.sha256"
    log "Extracting Android CMake ($CMAKE_VER)..."
    rm -rf "$CMAKE_DIR"
    mkdir -p "$CMAKE_ROOT"
    tar -xJf "$CMAKE_ARCHIVE" -C "$CMAKE_ROOT"
    rm -f "$CMAKE_ARCHIVE"
    ok "Android CMake installed at $CMAKE_DIR"
fi

# 4. Flutter SDK
if [ "$INSTALL_FLUTTER" = true ]; then
    [ -n "$FLUTTER_TAG" ] || FLUTTER_TAG="$(resolve_tag "flutter-")"
    FLUTTER_VER="${FLUTTER_TAG#flutter-}"
    FLUTTER_DIR="$PREFIX/opt/flutter"
    FLUTTER_URL="https://github.com/${REPO}/releases/download/${FLUTTER_TAG}/flutter_${FLUTTER_VER}_aarch64.tar.xz"
    FLUTTER_ARCHIVE="$TMPDIR/flutter.tar.xz"

    log "Downloading Flutter ($FLUTTER_VER)..."
    rm -f "$FLUTTER_ARCHIVE" "${FLUTTER_ARCHIVE}.st"
    axel -n 8 -o "$FLUTTER_ARCHIVE" "$FLUTTER_URL" || curl -fL -o "$FLUTTER_ARCHIVE" "$FLUTTER_URL" || die "Download failed: $FLUTTER_URL"

    SHA_LIST_URL="https://github.com/${REPO}/releases/download/${FLUTTER_TAG}/SHA256SUMS"
    if curl -fsSL "$SHA_LIST_URL" -o "${FLUTTER_ARCHIVE}.sums" 2>/dev/null; then
        expected="$(grep "flutter_${FLUTTER_VER}_aarch64.tar.xz" "${FLUTTER_ARCHIVE}.sums" | awk '{print $1}' | head -n1 || true)"
        if [ -n "$expected" ]; then
            printf '%s  %s\n' "$expected" "$FLUTTER_ARCHIVE" | sha256sum -c - >/dev/null || die "SHA-256 mismatch for Flutter"
            ok "SHA-256 verified"
        fi
        rm -f "${FLUTTER_ARCHIVE}.sums"
    fi

    log "Extracting Flutter SDK..."
    rm -rf "$FLUTTER_DIR"
    tar -xJf "$FLUTTER_ARCHIVE" -C "$PREFIX/opt"
    rm -f "$FLUTTER_ARCHIVE"

    cat > "$PREFIX/bin/flutter" <<EOF
#!/data/data/com.termux/files/usr/bin/bash
exec "$FLUTTER_DIR/bin/flutter" "\$@"
EOF
    chmod +x "$PREFIX/bin/flutter"
    chmod -R 755 "$FLUTTER_DIR/bin"

    if [ -d "$PREFIX/opt/android-sdk" ]; then
        "$PREFIX/bin/flutter" config --android-sdk "$PREFIX/opt/android-sdk" || true
        log "Accepting Android SDK licenses..."
        yes | "$PREFIX/bin/flutter" doctor --android-licenses >/dev/null 2>&1 || true
    fi
    ok "Flutter installed at $FLUTTER_DIR"
fi

# 5. Global Gradle init script (automatic aapt2FromMavenOverride)
log "Installing global Gradle init script (~/.gradle/init.d/termux-android.gradle)..."
mkdir -p "$HOME/.gradle/init.d"
INIT_URL="https://raw.githubusercontent.com/${REPO}/main/gradle/termux-android.gradle"
if [ -f "$(dirname "$0")/gradle/termux-android.gradle" ]; then
    cp "$(dirname "$0")/gradle/termux-android.gradle" "$HOME/.gradle/init.d/termux-android.gradle"
else
    curl -fsSL "$INIT_URL" -o "$HOME/.gradle/init.d/termux-android.gradle"
fi
ok "Gradle init script installed"

echo
echo -e "${BOLD}${GREEN}Setup complete!${RESET}"
echo -e "Verify with:"
echo -e "  java -version"
echo -e "  gradle --version"
echo -e "  sdkmanager --version"
[ "$INSTALL_FLUTTER" = true ] && echo -e "  flutter doctor -v"
