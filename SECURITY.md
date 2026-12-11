# Security Policy

## Supported Versions

Only the latest release of each component on `main` is actively supported with security updates:

| Component | Supported |
|---|---|
| `sdk-*` | Latest release |
| `ndk-*` | Latest release |
| `cmake-*` | Latest release |
| `flutter-*` | Latest release |
| `setup.sh` | `main` branch |

## Reporting a Vulnerability

Please **do not** open public GitHub Issues for security vulnerabilities.

Report vulnerabilities privately via [GitHub Security Advisories](https://github.com/yashmodi6/termux-android-dev/security/advisories/new), including:
- Affected component or script
- Steps to reproduce
- Potential impact

## Verification

All release archives published by this repository include `.sha256` checksums, which `setup.sh` verifies automatically before extracting.
