# termux-android-dev

Android SDK, Android NDK, CMake, Gradle, and Flutter toolchain for **Termux (`aarch64`)**, built via GitHub Actions.

## Requirements

- **Device**: Android (`aarch64` / arm64-v8a)
- **Termux**: Installed from F-Droid or GitHub Releases (not Google Play)
- **Storage**: ~3–5 GB free

---

## Option 1: Automated Setup (Recommended)

Run the installer in Termux:

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/setup.sh | bash
```

To skip optional components, download first and pass flags:

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/setup.sh -o setup.sh
bash setup.sh --no-ndk --no-flutter
```

Verify installation:

```bash
java -version
gradle --version
sdkmanager --version
flutter doctor -v
```

---

## Option 2: Manual Setup

### 1. Install Termux packages

```bash
pkg update -y
pkg install -y openjdk-21 gradle git curl axel xz-utils termux-tools which
```

### 2. Download and extract release archives

Replace `<TAG>` with the release tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases):

#### Android SDK

```bash
mkdir -p "$PREFIX/opt/android-sdk"
axel -n 8 -o "$TMPDIR/android-sdk.tar.xz" \
  "https://github.com/yashmodi6/termux-android-dev/releases/download/<SDK_TAG>/android-sdk-aarch64-linux-android.tar.xz"
tar -xJf "$TMPDIR/android-sdk.tar.xz" -C "$PREFIX/opt/android-sdk" --strip-components=1
rm -f "$TMPDIR/android-sdk.tar.xz"

if [ -d "$PREFIX/opt/android-sdk/cmdline-tools/bin" ]; then
  mkdir -p "$PREFIX/opt/android-sdk/cmdline-tools/latest"
  for f in "$PREFIX/opt/android-sdk"/cmdline-tools/*; do
    [ "$(basename "$f")" = "latest" ] || mv "$f" "$PREFIX/opt/android-sdk/cmdline-tools/latest/"
  done
fi
termux-fix-shebang "$PREFIX/opt/android-sdk"/cmdline-tools/latest/bin/*
ln -sf "$PREFIX/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager" "$PREFIX/bin/sdkmanager"
ln -sf "$PREFIX/opt/android-sdk/platform-tools/adb" "$PREFIX/bin/adb"
```

#### Android NDK

```bash
mkdir -p "$PREFIX/opt/android-ndk"
axel -n 8 -o "$TMPDIR/android-ndk.tar.xz" \
  "https://github.com/yashmodi6/termux-android-dev/releases/download/<NDK_TAG>/android-<NDK_TAG>-aarch64-linux-android.tar.xz"
tar -xJf "$TMPDIR/android-ndk.tar.xz" -C "$PREFIX/opt/android-ndk" --strip-components=1
rm -f "$TMPDIR/android-ndk.tar.xz"
```

#### Android CMake

```bash
mkdir -p "$PREFIX/opt/android-cmake"
axel -n 8 -o "$TMPDIR/android-cmake.tar.xz" \
  "https://github.com/yashmodi6/termux-android-dev/releases/download/<CMAKE_TAG>/cmake-aarch64-linux-android.tar.xz"
tar -xJf "$TMPDIR/android-cmake.tar.xz" -C "$PREFIX/opt/android-cmake"
rm -f "$TMPDIR/android-cmake.tar.xz"
```

#### Flutter SDK

```bash
FLUTTER_VER="<FLUTTER_VERSION>"
axel -n 8 -o "$TMPDIR/flutter.tar.xz" \
  "https://github.com/yashmodi6/termux-android-dev/releases/download/flutter-${FLUTTER_VER}/flutter_${FLUTTER_VER}_aarch64.tar.xz"
tar -xJf "$TMPDIR/flutter.tar.xz" -C "$PREFIX/opt"
rm -f "$TMPDIR/flutter.tar.xz"

cat > "$PREFIX/bin/flutter" << 'EOF'
#!/data/data/com.termux/files/usr/bin/bash
exec "/data/data/com.termux/files/usr/opt/flutter/bin/flutter" "$@"
EOF
chmod +x "$PREFIX/bin/flutter"
chmod -R 755 "$PREFIX/opt/flutter/bin"

flutter config --android-sdk "$PREFIX/opt/android-sdk"
```

### 3. Configure Gradle (`aapt2` override)

Install the global Gradle init script so `aapt2FromMavenOverride` is set automatically for all Gradle and Flutter builds:

```bash
mkdir -p "$HOME/.gradle/init.d"
curl -fsSL "https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/gradle/termux-android.gradle" \
  -o "$HOME/.gradle/init.d/termux-android.gradle"
```

### 4. Accept Android licenses

```bash
flutter doctor --android-licenses
```

---

## Building Apps

### Gradle (Java / Kotlin / Native C/C++)

Add to your project's `local.properties`:

```properties
sdk.dir=/data/data/com.termux/files/usr/opt/android-sdk
ndk.dir=/data/data/com.termux/files/usr/opt/android-ndk
cmake.dir=/data/data/com.termux/files/usr/opt/android-cmake/4.1.2
```

Build a debug or release APK:

```bash
./gradlew assembleDebug --no-daemon
./gradlew assembleRelease --no-daemon
```

### Flutter

```bash
flutter create myapp
cd myapp
flutter build apk --debug --split-per-abi
flutter build apk --release
```

### Sign a Release APK

```bash
keytool -genkey -v -keystore my-release-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias mykey

BUILD_TOOLS="$(ls -d "$PREFIX/opt/android-sdk/build-tools"/* | sort -V | tail -n1)"
"$BUILD_TOOLS/zipalign" -v 4 app-release-unsigned.apk app-release-aligned.apk
"$BUILD_TOOLS/apksigner" sign --ks my-release-key.jks --out app-release-signed.apk app-release-aligned.apk
"$BUILD_TOOLS/apksigner" verify --print-certs app-release-signed.apk
```

---

## Building Releases in GitHub Actions

Trigger the workflows from the **Actions** tab or with `gh`:

```bash
gh workflow run build-sdk.yml
gh workflow run build-ndk.yml
gh workflow run build-cmake.yml
gh workflow run build-flutter.yml
```

---

## Troubleshooting

- **Out of memory / build killed**: Lower the Gradle heap in `gradle.properties` (or `android/gradle.properties`):
  ```properties
  org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G
  ```
- **NDK version mismatch**: Check `grep Pkg.Revision "$PREFIX/opt/android-ndk/source.properties"` and set `ndkVersion` in `app/build.gradle.kts` to match.
