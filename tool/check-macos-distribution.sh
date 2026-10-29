#!/usr/bin/env bash
# Read-only acceptance gate. Never signs, notarizes, installs or launches an app.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: $0 'Cave POS.app' CavePOS-version-macos.dmg" >&2; exit 2; }
APP=$1
DMG=$2
[[ -d "$APP" && -f "$DMG" ]] || { echo 'Both app bundle and DMG are required.' >&2; exit 2; }
IDENTITY=$(codesign -dv --verbose=2 "$APP" 2>&1)
[[ "$IDENTITY" == *'Identifier=technology.cave.pos'* ]] || { echo 'Unexpected app identifier.' >&2; exit 1; }
[[ "$IDENTITY" == *'Authority=Developer ID Application:'* && "$IDENTITY" != *'Signature=adhoc'* ]] || { echo 'A Developer ID application signature is required.' >&2; exit 1; }
codesign --verify --deep --strict "$APP"
codesign --verify --strict "$DMG"
xcrun stapler validate "$DMG"
spctl --assess --type execute "$APP"
spctl --assess --type open --context context:primary-signature "$DMG"
shasum -a 256 "$DMG"
echo 'Signature/notarization gate passed. Device, upgrade and hardware acceptance are still required.'
