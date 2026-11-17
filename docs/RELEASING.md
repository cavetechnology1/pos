# Releasing Cave POS

## Current standalone offline beta lane

The free standalone product must not require Cave Accounts or network access.
Use [offline acceptance](pos-offline-release.md) and
`tool/build-macos-offline-beta.sh` for that lane. It requires an independently
reviewed, exact-source native acceptance record. It never creates that record,
bypasses checks, installs, edits the website/update feed, or deploys.

After native acceptance and source review:

```sh
CAVE_POS_OFFLINE_ACCEPTANCE_FILE=/path/to/reviewed-record.json \
  bash tool/build-macos-offline-beta.sh
```

This creates a separately named local offline-beta ZIP after a fresh normal
entrypoint build, identity/version checks, signature-integrity verification and
universal-architecture checks. It does not notarize or distribution-sign the app;
Gatekeeper may block it. Test the exact packaged artifact before an authorized
beta upload. Existing artifacts are preserved rather than silently overwritten.
The optional Cloud service remains off, so this is not a paid-plan or Cloud pilot.

The canonical online lane below is separate historical release tooling. Do not
use it as a prerequisite for free offline use, or silently substitute either lane
when the other fails. A beta deployment request is not evidence that native
acceptance has passed. No accepted customer record is committed in this repo.

## Canonical online packaging lane

Both platforms are released the same way: a script builds the installer, stages
it in `website/files/`, and updates the download page and the update feed
(`website/updates/latest.json`). Then you commit and deploy the website.

- Version: `version:` in `pubspec.yaml` (for example `1.2.0+3`; the part before
  the `+` is what the scripts and the update check use).
- Host: Firebase Hosting, project `cave-pos` (`pos.cave.technology`). The
  installers are served from `https://pos.cave.technology/files/`.
- The installers themselves are git-ignored (`website/files/*.exe|dmg|zip`);
  they only exist on the machine that built them until you deploy.
- Identifiers: app ID `technology.cave.pos`, company `Cave`, product `Cave POS`.
  The database file is `cave_pos.db` (an older `pos_desktop.db` is renamed on
  first launch, and older backups still restore).

## Identity gate: validation is not distribution

Read [POS identity release requirements](pos-release-identity.md) first. Current
source publication does not establish live Accounts/profile/provenance/retirement
acceptance. Bare release builds now fail without an explicit build purpose.
Isolated release-mode QA uses `CAVE_POS_BUILD_PURPOSE=validation` and must not be
distributed, staged or installed against real user state. This path remains
available before acceptance so release-mode validation is not a circular gate.

Canonical online packagers require both `CAVE_ACCOUNTS_ENABLED=true` and
`CAVE_POS_CANONICAL_PROFILE_ENABLED=true`, plus
`CAVE_POS_RELEASE_ACCEPTANCE_FILE` pointing to a separately reviewed, exact-source,
target-platform evidence record. They never enable these values themselves.
The preflight checks local record/artifact integrity, not live truth or authority.
No record is supplied here. Old-output reuse (`--website-only` / `-SkipBuild`) is
unsupported. No signing, packaging, staging or installer downloads begin if the
preflight fails. Final customer artifact smoke/hash checks remain mandatory.

## Before a canonical online release

1. Complete the identity gate above, then `git pull`, `flutter pub get` and `flutter analyze`.
2. `flutter test` (about 5 minutes).
3. Bump `version:` in `pubspec.yaml` and commit.

## Windows (done on a Windows PC)

Needs Flutter and Inno Setup 6
(`winget install -e --id JRSoftware.InnoSetup --source winget`).

```powershell
powershell -File tool\build-windows-release.ps1
```

This builds `build\windows\x64\runner\Release`, compiles
`windows\installer\cave_pos.iss` into `build\installer\`, stages
`website\files\CavePOS-<version>-beta-windows-x64-setup.exe`, and updates the
page and feed.

- The installer installs per user (no admin rights) with AppId
  `technology.cave.pos`. `windows\installer\cave_pos_setup.ico` is a classic BMP
  icon built from the Cave POS artwork. Do not point `SetupIconFile` at
  `windows\runner\resources\app_icon.ico`: its PNG-compressed entries make
  Inno Setup's installer fail to start.
- The installer is **not code-signed**, so Windows SmartScreen shows "Windows
  protected your PC" (More info, then Run anyway). The downloads page says so.
  Signing needs a certificate (Azure Trusted Signing or an OV/EV certificate).

## macOS (done on a Mac)

Needs a Mac with Xcode (and its command line tools), CocoaPods, Flutter, and
Node.js for the Firebase CLI. Minimum supported macOS is 12.

```bash
git pull
flutter pub get
tool/build-macos-release.sh                 # unsigned beta DMG
```

For a signed, notarized DMG (no Gatekeeper warning) you need an Apple Developer
ID. One time:

```bash
xcrun notarytool store-credentials cave-notary \
  --apple-id <apple-id> --team-id <TEAMID> --password <app-specific-password>
```

then:

```bash
SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)" \
NOTARY_PROFILE=cave-notary \
tool/build-macos-release.sh
```

The script builds `build/macos/Build/Products/Release/Cave POS.app` (a
universal Apple Silicon and Intel build), signs it with the hardened runtime and
`macos/Runner/Release.entitlements`, wraps it in
`CavePOS-<version>-beta-macos.dmg`, notarizes and staples it, stages it in
`website/files/`, and updates the page and feed.

Without `SIGN_IDENTITY`, the app is not signed with an Apple distribution
identity or notarized. Gatekeeper may warn or block installation; do not promise
that a particular opening method works. Test the intended macOS versions and
make the limitation clear before offering the manual beta.

The script also changes the shared update-feed version and can fetch other
installers. Do not run it for a Mac-only manual beta that must preserve the
Windows download and shared update feed. Build and review that candidate
separately, then stage its distinct download with explicit beta warnings.

Already prepared for the Mac build (checked from Windows, not run on a Mac):

- Bundle ID `technology.cave.pos` (matches `macos/Runner/GoogleService-Info.plist`).
- App icon is the Cave POS icon; name `Cave POS`; copyright `Cave`.
- `Release.entitlements`: sandbox, outgoing network, **incoming network** (the
  customer display runs a small LAN server), file access and printing.
- The update check hands macOS the `download_url_macos` link from the feed.

First things to check on the Mac: the build succeeds (`pod install` runs
automatically), the app opens, a sale can be completed and printed, backup and
restore work, the customer display connects from another device, and if you
upgrade over a 1.0.0 beta, the existing shop data is still there.

## Publish

Windows and macOS can be built on different machines. A hosting deploy replaces
the whole site, so each script also downloads the other platform's installer from
the live site if it is not on that machine (the feed says which). The scripts only touch
their own platform's link, so build one, commit, then build the other on top.
Commit the `website/` changes (not the installers), then:

```bash
firebase deploy --only hosting --project cave-pos
```

Verify afterwards:

- `https://pos.cave.technology/updates/latest.json` shows the new version and
  the platform links.
- Each installer downloads, and its SHA-256 matches the one on the downloads page.

The offline-beta packager requires a fresh reviewed worktree with no `build/macos`
tree and the default Flutter build directory. It refuses existing native outputs
without removing them, and refuses a no-op build that produces no new app. It does
not change global Flutter configuration. Preserve old artifacts rather than clearing
them to satisfy this requirement.

Output filenames include the marketing version and build number. Both are checked
against the bundle. Output paths cannot be symlinks; a worktree lock prevents
concurrent packagers. Archive creation uses private same-filesystem staging and ZIP
integrity validation before atomic no-overwrite publication. Failed packaging does
not leave a partial final ZIP. Existing final paths, including dangling symlinks,
are preserved and cause failure. The source/evidence preflight is repeated before
publication; temporary staging files are never acceptance evidence.
