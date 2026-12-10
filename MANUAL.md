# Manual Setup (`aarch64` Termux)

## 1. Install Prerequisites

```bash
pkg update -y
```

```bash
pkg install -y openjdk-21 gradle git curl axel xz-utils termux-tools which
```

## 2. Android SDK

Replace `<SDK_TAG>` with the latest `sdk-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
mkdir -p "$PREFIX/opt/android-sdk"
```

```bash
axel -n 8 -o "$TMPDIR/android-sdk.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<SDK_TAG>/android-sdk-aarch64-linux-android.tar.xz"
```

```bash
tar -xJf "$TMPDIR/android-sdk.tar.xz" -C "$PREFIX/opt/android-sdk" --strip-components=1
```

```bash
rm -f "$TMPDIR/android-sdk.tar.xz"
```

```bash
mkdir -p "$PREFIX/opt/android-sdk/cmdline-tools/latest"
```

```bash
for f in "$PREFIX/opt/android-sdk"/cmdline-tools/*; do [ "$(basename "$f")" = "latest" ] || mv "$f" "$PREFIX/opt/android-sdk/cmdline-tools/latest/"; done
```

```bash
termux-fix-shebang "$PREFIX/opt/android-sdk"/cmdline-tools/latest/bin/*
```

```bash
ln -sf "$PREFIX/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager" "$PREFIX/bin/sdkmanager"
```

```bash
ln -sf "$PREFIX/opt/android-sdk/platform-tools/adb" "$PREFIX/bin/adb"
```

## 3. Android NDK

Replace `<NDK_TAG>` with the latest `ndk-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
mkdir -p "$PREFIX/opt/android-ndk"
```

```bash
axel -n 8 -o "$TMPDIR/android-ndk.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<NDK_TAG>/android-<NDK_TAG>-aarch64-linux-android.tar.xz"
```

```bash
tar -xJf "$TMPDIR/android-ndk.tar.xz" -C "$PREFIX/opt/android-ndk" --strip-components=1
```

```bash
rm -f "$TMPDIR/android-ndk.tar.xz"
```

## 4. Android CMake

Replace `<CMAKE_TAG>` with the latest `cmake-*` tag from [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
mkdir -p "$PREFIX/opt/android-cmake"
```

```bash
axel -n 8 -o "$TMPDIR/android-cmake.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/<CMAKE_TAG>/cmake-aarch64-linux-android.tar.xz"
```

```bash
tar -xJf "$TMPDIR/android-cmake.tar.xz" -C "$PREFIX/opt/android-cmake"
```

```bash
rm -f "$TMPDIR/android-cmake.tar.xz"
```

## 5. Flutter SDK

Replace `<FLUTTER_VERSION>` with the version from the latest `flutter-*` tag in [Releases](https://github.com/yashmodi6/termux-android-dev/releases).

```bash
axel -n 8 -o "$TMPDIR/flutter.tar.xz" "https://github.com/yashmodi6/termux-android-dev/releases/download/flutter-<FLUTTER_VERSION>/flutter_<FLUTTER_VERSION>_aarch64.tar.xz"
```

```bash
tar -xJf "$TMPDIR/flutter.tar.xz" -C "$PREFIX/opt"
```

```bash
rm -f "$TMPDIR/flutter.tar.xz"
```

```bash
printf '#!/data/data/com.termux/files/usr/bin/bash\nexec "/data/data/com.termux/files/usr/opt/flutter/bin/flutter" "$@"\n' > "$PREFIX/bin/flutter"
```

```bash
chmod +x "$PREFIX/bin/flutter"
```

```bash
chmod -R 755 "$PREFIX/opt/flutter/bin"
```

```bash
flutter config --android-sdk "$PREFIX/opt/android-sdk"
```

```bash
yes | flutter doctor --android-licenses
```

## 6. Global Gradle `aapt2` Override

```bash
mkdir -p "$HOME/.gradle/init.d"
```

```bash
curl -fsSL "https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/gradle/termux-android.gradle" -o "$HOME/.gradle/init.d/termux-android.gradle"
```

## 7. Sign & Install a Release APK

```bash
keytool -genkey -v -keystore my-release-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias mykey
```

```bash
"$PREFIX/opt/android-sdk/build-tools/$(ls "$PREFIX/opt/android-sdk/build-tools" | sort -V | tail -n1)/zipalign" -v 4 app-release-unsigned.apk app-release-aligned.apk
```

```bash
"$PREFIX/opt/android-sdk/build-tools/$(ls "$PREFIX/opt/android-sdk/build-tools" | sort -V | tail -n1)/apksigner" sign --ks my-release-key.jks --out app-release-signed.apk app-release-aligned.apk
```

```bash
"$PREFIX/opt/android-sdk/build-tools/$(ls "$PREFIX/opt/android-sdk/build-tools" | sort -V | tail -n1)/apksigner" verify --print-certs app-release-signed.apk
```

```bash
adb install -r app-release-signed.apk
```

## 8. Troubleshooting

Lower Gradle heap in `gradle.properties` (or `android/gradle.properties`) on low-RAM devices:

```properties
org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G
```

Check installed NDK version for `ndkVersion` in `app/build.gradle.kts`:

```bash
grep Pkg.Revision "$PREFIX/opt/android-ndk/source.properties"
```
