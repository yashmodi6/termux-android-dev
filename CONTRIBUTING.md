# Contributing to termux-android-dev

Contributions are welcome! Please keep changes focused on **`aarch64` Termux** support.

## Getting Started

1. Fork the repository and create a branch from `main`.
2. Make your changes and test them on an `aarch64` Termux device (or via GitHub Actions on your fork).
3. Keep changes minimal and avoid adding non-`aarch64` or non-Android platform code.

## Checks

Before opening a pull request, validate modified scripts:

```bash
bash -n setup.sh
```

For Python build scripts:

```bash
python3 -m py_compile flutter/build.py sdk/builder/*.py
```

## Commit Style

Use [Conventional Commits](https://www.conventionalcommits.org/) without scopes:
- `feat:` new feature or capability
- `fix:` bug fix
- `ci:` GitHub Actions / workflow changes
- `docs:` documentation updates
- `chore:` maintenance and cleanup

## Pull Requests

- Describe what changed and how it was tested.
- Link any related issues.
