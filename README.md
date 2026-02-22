# Cave POS Desktop

Offline-first desktop POS system built with Flutter.

## Website (pos.cave.technology)

- A complete deployable static website package is available under `website/`.
- It includes landing pages, legal pages, support page, and update feed endpoint (`website/updates/latest.json`).
- Deployment and release-feed instructions: `website/README.md`.

## Supported Platforms

- macOS
- Windows
- Linux

## Versioning and Releases

- App version is defined in `pubspec.yaml` under `version`.
- Use semantic versioning:
	- Major: breaking changes
	- Minor: backward-compatible features
	- Patch: backward-compatible fixes
- Recommended release tag format: `vX.Y.Z`

Example:

- `version: 1.2.0+5` in `pubspec.yaml`
- release tag: `v1.2.0`

## Build and Package

### Prerequisites

- Flutter SDK (stable)
- Platform toolchains configured:
	- Xcode for macOS
	- Visual Studio Build Tools for Windows
	- GCC/CMake toolchain for Linux

### General Build

1. Install dependencies
	 - `flutter pub get`
2. Run static checks
	 - `flutter analyze`
3. Run tests
	 - `flutter test`

### macOS

- Build: `flutter build macos --release`
- Output app bundle under `build/macos/Build/Products/Release/`
- For customer distribution, sign and notarize the app or package in a DMG/PKG.

### Windows

- Build: `flutter build windows --release`
- Output under `build/windows/x64/runner/Release/`
- Distribute via signed installer (MSIX/EXE preferred).

### Linux

- Build: `flutter build linux --release`
- Output under `build/linux/x64/release/bundle/`
- Package as AppImage/DEB/RPM according to your target distro.

## Install and First Run

1. Install the app from a trusted release artifact.
2. Launch app.
3. Sign in with owner credentials.
4. Immediately review:
	 - Shop profile and base currency
	 - Backup destination and schedule
	 - User accounts and roles

## Updating the App

Recommended distribution model:

- Host binaries in GitHub Releases.
- Host a lightweight update manifest on `pos.cave.technology`.
- App checks current version against manifest version.

### Update Checklist

1. Back up data before upgrading.
2. Download installer/binary for the same platform.
3. Close app and install update.
4. Launch and verify:
	 - Login works
	 - Sales and products load
	 - Receipt printing works
	 - Backup runs successfully

## Backup and Restore

### Backup

- Open Settings > Backup & Restore.
- Configure destination and schedule.
- Create manual backup before upgrades.

### Restore

- Open Settings > Backup & Restore.
- Select backup archive and confirm restore.
- Validate restored data by checking products, customers, and recent sales.

## Troubleshooting

### App does not start

- Run from terminal to capture logs:
	- `flutter run -d macos`
	- `flutter run -d windows`
	- `flutter run -d linux`

### Backup preview/open fails

- Ensure backup files are readable by the current OS user.
- Prefer app-owned directories for backup storage.
- Retry by selecting local `.db` or `.zip` backup files.

### Version shown in UI is wrong

- Confirm `version` in `pubspec.yaml` is updated.
- Rebuild release artifacts after version change.

### Icon or branding changes do not appear

- Regenerate launcher icons:
	- `dart run flutter_launcher_icons`
- Rebuild and reinstall app.

## Release Notes Template

For each release, document:

- Version and date
- New features
- Fixes
- Database migration notes (if any)
- Upgrade instructions

## Security and Access Recovery (Operational)

- Keep at least one owner account active.
- Keep regular encrypted backups.
- Define an internal credential recovery SOP:
	- identity verification
	- controlled reset action
	- post-reset forced password change

