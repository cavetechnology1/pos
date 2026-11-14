#!/usr/bin/env bash
# Builds the macOS release, packs it into a DMG, optionally signs and notarizes
# it, stages it for the website and updates the download page and update feed.
#
# Usage (on a Mac, from anywhere in the repository):
#   tool/build-macos-release.sh                      # unsigned beta DMG
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" \
#   NOTARY_PROFILE=cave-notary tool/build-macos-release.sh   # signed + notarized
#   Reusing an old DMG with --website-only is intentionally unsupported.
#
# One-time notarization setup:
#   xcrun notarytool store-credentials cave-notary --apple-id <id> --team-id <TEAMID> --password <app-specific-password>
#
# The version comes from pubspec.yaml. Publishing is a separate step:
#   firebase deploy --only hosting --project cave-pos
set -euo pipefail
cd "$(dirname "$0")/.."

# No legacy binary can be staged as a canonical customer release. Run before
# reading build outputs, Flutter, signing, packaging, website edits or downloads.
if [[ $# -ne 0 ]]; then
  echo "Release reuse/extra arguments are unsupported; a reviewed fresh build is required." >&2
  exit 1
fi
check_identity() {
  dart tool/check_release_identity.dart \
  --accounts-enabled="${CAVE_ACCOUNTS_ENABLED:-false}" \
  --canonical-profile-enabled="${CAVE_POS_CANONICAL_PROFILE_ENABLED:-false}" \
  --platform=macos --acceptance-file="${CAVE_POS_RELEASE_ACCEPTANCE_FILE:-}"
}
ACCEPTANCE_SHA=$(check_identity)
[[ "$ACCEPTANCE_SHA" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid preflight digest." >&2; exit 1; }

VERSION=$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' pubspec.yaml | head -1)
APP="build/macos/Build/Products/Release/Cave POS.app"
NAME="CavePOS-${VERSION}-beta-macos.dmg"
DMG="build/${NAME}"
URL="https://pos.cave.technology/files/${NAME}"

if [[ $# -eq 0 ]]; then
  [[ "$(uname)" == "Darwin" ]] || { echo "This script must run on macOS." >&2; exit 1; }

  flutter build macos --release \
    --dart-define=CAVE_ACCOUNTS_ENABLED="${CAVE_ACCOUNTS_ENABLED:-false}" \
    --dart-define=CAVE_POS_CANONICAL_PROFILE_ENABLED="${CAVE_POS_CANONICAL_PROFILE_ENABLED:-false}" \
    --dart-define=CAVE_POS_BUILD_PURPOSE=customer \
    --dart-define=CAVE_POS_RELEASE_ACCEPTANCE_SHA256="$ACCEPTANCE_SHA"
  [[ "$(check_identity)" == "$ACCEPTANCE_SHA" ]] || { echo "Release evidence/source changed during build." >&2; exit 1; }
  [[ -d "$APP" ]] || { echo "Build output not found: $APP" >&2; exit 1; }

  if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    # Hardened runtime + the sandbox entitlements are required for notarization.
    codesign --force --deep --options runtime --timestamp \
      --entitlements macos/Runner/Release.entitlements \
      --sign "$SIGN_IDENTITY" "$APP"
    codesign --verify --deep --strict --verbose=2 "$APP"
  else
    echo "NOTE: SIGN_IDENTITY not set. The app is not signed for distribution;"
    echo "      Gatekeeper may warn or block installation; verify on the target macOS version."
  fi

  STAGE=$(mktemp -d)
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  rm -f "$DMG"
  hdiutil create -volname "Cave POS" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
  rm -rf "$STAGE"

  if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
    if [[ -n "${NOTARY_PROFILE:-}" ]]; then
      xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
      xcrun stapler staple "$DMG"
      xcrun stapler validate "$DMG"
    else
      echo "NOTE: NOTARY_PROFILE not set, so the DMG is signed but not notarized."
    fi
  fi
fi

[[ -f "$DMG" ]] || { echo "Missing $DMG" >&2; exit 1; }
mkdir -p website/files
cp "$DMG" "website/files/${NAME}"
SHA=$(shasum -a 256 "website/files/${NAME}" | cut -d' ' -f1)
export URL SHA VERSION

# Download page: macOS link and checksum line (added the first time, then updated).
perl -CSD -0pi -e '
  s/href="[^"]*"(?=\s+data-i18n="dl\.macos_btn")/href="$ENV{URL}"/;
  my $line = qq{<p class="muted sha-macos" style="font-size:.85em;word-break:break-all">v$ENV{VERSION} beta \x{b7} SHA-256: $ENV{SHA}</p>};
  unless (s/<p class="muted sha-macos"[^>]*>[^<]*<\/p>/$line/) {
    s/(data-i18n="dl\.macos_btn">[^<]*<\/a>)/$1\n          $line/;
  }
' website/downloads.html

# Update feed: the macOS link (added the first time, then updated) and the version.
perl -CSD -0pi -e '
  s/"version":\s*"[^"]*"/"version": "$ENV{VERSION}"/;
  unless (s/"download_url_macos":\s*"[^"]*"/"download_url_macos": "$ENV{URL}"/) {
    s/("download_url_windows":\s*"[^"]*",)/$1\n  "download_url_macos": "$ENV{URL}",/;
  }
' website/updates/latest.json

echo "DMG      : website/files/${NAME}"
echo "SHA-256  : ${SHA}"
echo "Next     : review the diff, commit, then: firebase deploy --only hosting --project cave-pos"

# A hosting deploy replaces the whole site, so keep the other platforms'
# installers: fetch any the feed lists that are not on this machine yet.
for u in $(grep -oE 'https://pos\.cave\.technology/files/[^"]+' website/updates/latest.json); do
  f="website/files/${u##*/}"
  [[ -f "$f" ]] || { echo "Fetching ${u##*/} from the live site..."; curl -fL --output "$f" "$u"; }
done
