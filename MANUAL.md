# Manual Setup (`aarch64` Termux)

## 1. Install Prerequisites

```bash
pkg update -y
pkg install -y openjdk-21 gradle git curl axel xz-utils termux-tools which
```

## 2. Android SDK

Replace `<SDK_TAG>` with the latest `sdk-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

Download and extract (stripping the top-level archive folder):

```bash
mkdir -p "$PREFIX/opt/android-sdk"
axel -n 8 -o "$TMPDIR/android-sdk.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<SDK_TAG>/<SDK_TAG>-aarch64.tar.xz"
tar -xJf "$TMPDIR/android-sdk.tar.xz" -C "$PREFIX/opt/android-sdk" --strip-components=1
rm -f "$TMPDIR/android-sdk.tar.xz"
```

Arrange `cmdline-tools` into the `latest/` layout required by `sdkmanager`:

```bash
mkdir -p "$PREFIX/opt/android-sdk/cmdline-tools/latest"
for f in "$PREFIX/opt/android-sdk"/cmdline-tools/*; do
  [ "$(basename "$f")" = "latest" ] || mv "$f" "$PREFIX/opt/android-sdk/cmdline-tools/latest/"
done
```

Fix Termux shebangs and symlink `sdkmanager` and `adb`:

```bash
termux-fix-shebang "$PREFIX/opt/android-sdk"/cmdline-tools/latest/bin/*
ln -sf "$PREFIX/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager" "$PREFIX/bin/sdkmanager"
ln -sf "$PREFIX/opt/android-sdk/platform-tools/adb" "$PREFIX/bin/adb"
```

Accept licenses and install an Android API platform:

```bash
sdkmanager --licenses
sdkmanager "platforms;android-36"
```

## 3. Android NDK

Replace `<NDK_TAG>` with the latest `ndk-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
mkdir -p "$PREFIX/opt/android-ndk"
axel -n 8 -o "$TMPDIR/android-ndk.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<NDK_TAG>/<NDK_TAG>-aarch64.tar.xz"
tar -xJf "$TMPDIR/android-ndk.tar.xz" -C "$PREFIX/opt/android-ndk" --strip-components=1
rm -f "$TMPDIR/android-ndk.tar.xz"
```

## 4. Android CMake

Replace `<CMAKE_TAG>` with the latest `cmake-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
mkdir -p "$PREFIX/opt/android-cmake"
axel -n 8 -o "$TMPDIR/android-cmake.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<CMAKE_TAG>/<CMAKE_TAG>-aarch64.tar.xz"
tar -xJf "$TMPDIR/android-cmake.tar.xz" -C "$PREFIX/opt/android-cmake"
rm -f "$TMPDIR/android-cmake.tar.xz"
```

## 5. Flutter SDK

Replace `<FLUTTER_TAG>` with the latest `flutter-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

Download and extract:

```bash
axel -n 8 -o "$TMPDIR/flutter.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<FLUTTER_TAG>/<FLUTTER_TAG>-aarch64.tar.xz"
tar -xJf "$TMPDIR/flutter.tar.xz" -C "$PREFIX/opt"
rm -f "$TMPDIR/flutter.tar.xz"
```

Symlink `flutter` & `dart` and point Flutter at the Android SDK:

```bash
ln -sf "$PREFIX/opt/flutter/bin/flutter" "$PREFIX/bin/flutter"
ln -sf "$PREFIX/opt/flutter/bin/dart" "$PREFIX/bin/dart"
chmod -R 755 "$PREFIX/opt/flutter/bin"
flutter config --android-sdk "$PREFIX/opt/android-sdk"
```

## 6. Global Gradle Configuration

Install the init script (auto-configures `buildToolsVersion`, `ndkVersion`, and `ndkPath` per project):

```bash
mkdir -p "$HOME/.gradle/init.d"
curl -fsSL "https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/gradle/termux-android.gradle" -o "$HOME/.gradle/init.d/termux-android.gradle"
```

Point AGP at the installed `aarch64` `aapt2` instead of downloading Google's `x86_64` binary:

```bash
echo "android.aapt2FromMavenOverride=$(ls -d "$PREFIX/opt/android-sdk/build-tools"/*/aapt2 | sort -V | tail -n1)" >> "$HOME/.gradle/gradle.properties"
```

## 7. Sign & Install a Release APK

Generate a signing keystore (once):

```bash
keytool -genkey -v -keystore my-release-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias mykey
```

Align, sign, and verify using the newest installed `build-tools`:

```bash
BUILD_TOOLS="$(ls -d "$PREFIX/opt/android-sdk/build-tools"/* | sort -V | tail -n1)"
"$BUILD_TOOLS/zipalign" -v 4 app-release-unsigned.apk app-release-aligned.apk
"$BUILD_TOOLS/apksigner" sign --ks my-release-key.jks --out app-release-signed.apk app-release-aligned.apk
"$BUILD_TOOLS/apksigner" verify --print-certs app-release-signed.apk
```

Install via ADB:

```bash
adb install -r app-release-signed.apk
```

## 8. Troubleshooting

Lower Gradle heap in `gradle.properties` (or `android/gradle.properties`) on low-RAM devices:

```properties
org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G
```

Check installed NDK revision if a project requires an explicit `ndkVersion`:

```bash
grep Pkg.Revision "$PREFIX/opt/android-ndk/source.properties"
```
