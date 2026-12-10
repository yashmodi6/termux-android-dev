# termux-android-dev

<p align="left">
  <img src="https://img.shields.io/badge/Arch-aarch64-007ec6?style=for-the-badge" alt="aarch64">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT License"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/releases"><img src="https://img.shields.io/github/downloads/yashmodi6/termux-android-dev/total?style=for-the-badge&color=2ea44f" alt="Downloads"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/stargazers"><img src="https://img.shields.io/github/stars/yashmodi6/termux-android-dev?style=for-the-badge&color=ffd700" alt="Stars"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-sdk.yml?style=for-the-badge&label=SDK" alt="SDK Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-ndk.yml?style=for-the-badge&label=NDK" alt="NDK Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-cmake.yml?style=for-the-badge&label=CMake" alt="CMake Build"></a>
  <a href="https://github.com/yashmodi6/termux-android-dev/actions"><img src="https://img.shields.io/github/actions/workflow/status/yashmodi6/termux-android-dev/build-flutter.yml?style=for-the-badge&label=Flutter" alt="Flutter Build"></a>
</p>

Android SDK, Android NDK, CMake, Gradle, and Flutter (`debug`, `profile`, `release`) for **Termux (`aarch64`)**.

## Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/setup.sh | bash
```

Prefer step-by-step commands? See [MANUAL.md](MANUAL.md).

### Selective / Pinned Install

```bash
curl -fsSL https://raw.githubusercontent.com/yashmodi6/termux-android-dev/main/setup.sh -o setup.sh
bash setup.sh --sdk --flutter
```

- `--sdk` / `--ndk` / `--cmake` / `--flutter` — install only selected components (default: all)
- Pin a version with `=<ver>`, e.g. `--sdk=37.0.0`, `--ndk=r30`, `--cmake=4.1.2`, `--flutter=3.51.0-0.2.pre`

## Usage

### Gradle (Java / Kotlin / Native C/C++)

Add to `local.properties`:

```properties
sdk.dir=/data/data/com.termux/files/usr/opt/android-sdk
ndk.dir=/data/data/com.termux/files/usr/opt/android-ndk
cmake.dir=/data/data/com.termux/files/usr/opt/android-cmake/4.1.2
```

```bash
./gradlew assembleDebug --no-daemon
./gradlew assembleRelease --no-daemon
```

### Flutter

```bash
flutter create myapp && cd myapp
flutter build apk --debug --split-per-abi
flutter build apk --profile
flutter build apk --release
```

## Updating

Re-run `setup.sh` to update the toolchain. Do not run `flutter upgrade`.

```bash
sdkmanager "platforms;android-36"
```

## Star History

<a href="https://www.star-history.com/#yashmodi6/termux-android-dev&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date" />
    <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=yashmodi6/termux-android-dev&type=Date" />
  </picture>
</a>
