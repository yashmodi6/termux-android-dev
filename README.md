<h1 align="center">termux-android-dev</h1>

<p align="center">
  <strong>Android SDK, Android NDK, CMake, Gradle, and Flutter for Termux (<code>aarch64</code>).</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Arch-aarch64-007ec6?style=for-the-badge" alt="aarch64">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/releases"><img src="https://img.shields.io/github/downloads/yashmodi6/termux-android-dev/total?style=for-the-badge&color=2ea44f" alt="Downloads"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/stargazers"><img src="https://img.shields.io/github/stars/yashmodi6/termux-android-dev?style=for-the-badge&color=ffd700" alt="Stars"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-sdk.yml?style=for-the-badge&label=SDK" alt="SDK Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-ndk.yml?style=for-the-badge&label=NDK" alt="NDK Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-cmake.yml?style=for-the-badge&label=CMake" alt="CMake Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-flutter.yml?style=for-the-badge&label=Flutter" alt="Flutter Build"></a>
</p>

---

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/setup.sh | bash
```

Then accept SDK licenses and install an Android API platform:

```bash
sdkmanager --licenses && sdkmanager "platforms;android-36"
```

Prefer step-by-step commands? See [MANUAL.md](MANUAL.md).

### What `setup.sh` does
- Installs `openjdk-21`, `gradle`, and Termux tools.
- Downloads, SHA-256 verifies, and extracts SDK, NDK, CMake, and Flutter into `$PREFIX/opt/`.
- Links `sdkmanager`, `adb`, `flutter`, and `dart` to `$PREFIX/bin/`.
- Configures Gradle globally (`~/.gradle/gradle.properties` + `~/.gradle/init.d/termux-android.gradle`).

### Options

| Flag | Description |
|---|---|
| *(none)* | Install all components (latest) |
| `--sdk[=<ver>]` | Android SDK (`--sdk` or `--sdk=37.0.0`) |
| `--ndk[=<ver>]` | Android NDK (`--ndk` or `--ndk=r30`) |
| `--cmake[=<ver>]` | CMake & Ninja (`--cmake` or `--cmake=4.1.2`) |
| `--flutter[=<ver>]` | Flutter SDK (`--flutter` or `--flutter=3.51.0-0.2.pre`) |
| `--force` | Reinstall even if already up to date |

## Usage

```bash
export ANDROID_HOME="$PREFIX/opt/android-sdk"
./gradlew assembleDebug --no-daemon
```

## Updating

Re-run `setup.sh` to update tools (skips already up-to-date components; do not run `flutter upgrade`).

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/uninstall.sh | bash
```

Removes installed tools, `$PREFIX/bin/` symlinks, global Gradle overrides, and Gradle/Android/Pub caches.

## Star History

<p align="center">
  <a href="https://www.star-history.com/#yashmodi6/termux-android-dev&Date">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date&theme=dark" />
      <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date" />
      <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date" />
    </picture>
  </a>
</p>
