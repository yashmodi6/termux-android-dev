#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Termux Android + Gradle + Flutter Uninstall Script
# Repository: https://github.com/yashmodi6/termux-android-dev

PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"

CYAN='\033[0;36m'
GREEN='\033[0;32m'
BOLD='\033[1m'
RESET='\033[0m'

log() { echo -e "${CYAN}[*]${RESET} $*"; }
ok()  { echo -e "${GREEN}[✓]${RESET} $*"; }

usage() {
    cat <<EOF
Usage: $(basename "$0") [-h|--help]

Remove Android SDK, NDK, CMake, Flutter, caches, and global Gradle overrides installed by setup.sh.
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        *)         echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

log "Removing SDK, NDK, CMake, and Flutter..."
rm -rf "$PREFIX/opt/android-sdk" "$PREFIX/opt/android-ndk" "$PREFIX/opt/android-cmake" "$PREFIX/opt/flutter"

log "Removing symlinks from $PREFIX/bin..."
rm -f "$PREFIX/bin/sdkmanager" "$PREFIX/bin/adb" "$PREFIX/bin/flutter" "$PREFIX/bin/dart"

log "Removing global Gradle overrides..."
rm -f "$HOME/.gradle/init.d/termux-android.gradle"
if [ -f "$HOME/.gradle/gradle.properties" ]; then
    sed -i '/^android\.aapt2FromMavenOverride=/d' "$HOME/.gradle/gradle.properties"
fi

log "Removing Gradle, Android, Flutter, and Pub caches..."
rm -rf "$HOME/.gradle/caches" "$HOME/.android" "$HOME/.config/flutter" "$HOME/.dart-tool" "$HOME/.pub-cache"

echo
ok "${BOLD}Uninstall complete!${RESET}"
echo -e "If you no longer use the Termux packages installed by setup.sh, you can also run:"
echo -e "  pkg uninstall openjdk-21 gradle git curl axel xz-utils termux-tools which"
