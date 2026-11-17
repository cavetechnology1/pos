#!/usr/bin/env bash
# Package only the reviewed free/offline POS lane. Never deploy or edit feeds.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -ne 0 ]]; then
  echo "No arguments supported. Set CAVE_POS_OFFLINE_ACCEPTANCE_FILE explicitly." >&2
  exit 1
fi
[[ "$(uname -s)" == Darwin ]] || { echo "This packager requires macOS." >&2; exit 1; }
if [[ -n "${XCODE_XCCONFIG_FILE:-}" || -n "${DART_DEFINES:-}" ]]; then
  echo "External Xcode/Dart build overrides are unsupported in this lane." >&2
  exit 1
fi
record="${CAVE_POS_OFFLINE_ACCEPTANCE_FILE:-}"
[[ -n "$record" ]] || { echo "Exact-source reviewed offline acceptance is required." >&2; exit 1; }
check_offline() {
  dart tool/check_offline_release.dart \
    --accounts-enabled=false \
    --canonical-profile-enabled=false \
    --legacy-shops-enabled=false \
    --restaurant-enabled=false \
    --qa-enabled=false \
    --platform=macos \
    --acceptance-file="$record"
}
acceptance=$(check_offline)
[[ "$acceptance" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid offline preflight digest." >&2; exit 1; }
version=$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+)(\+[0-9]+)?[[:space:]]*$/\1/p' pubspec.yaml)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Expected an explicit release version." >&2; exit 1; }
build_number=$(sed -nE 's/^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+\+([0-9]+)[[:space:]]*$/\1/p' pubspec.yaml)
[[ "$build_number" =~ ^[0-9]+$ ]] || { echo "Expected an explicit numeric build number." >&2; exit 1; }
app='build/macos/Build/Products/Release/Cave POS.app'
output="build/offline-beta/CavePOS-${version}-b${build_number}-beta-macos-offline.zip"
check_output_paths() {
  python3 - "$output" <<'PATHS'
import os, stat, sys
from pathlib import Path
for name in ('build', 'build/offline-beta'):
    if os.path.lexists(name):
        mode=os.lstat(name).st_mode
        if not stat.S_ISDIR(mode):
            raise SystemExit('Output ancestors must be regular directories, not symlinks')
if os.path.lexists('build/macos'):
    raise SystemExit('Existing macOS build tree preserved; use a fresh reviewed worktree')
if os.path.lexists(sys.argv[1]):
    raise SystemExit('Existing final artifact preserved; review it before another build')
PATHS
}
check_output_paths
mkdir -p build
lock='build/.offline-beta-packager.lock'
mkdir "$lock" 2>/dev/null || { echo "Another package operation owns this worktree; existing lock preserved." >&2; exit 1; }
stage=''
cleanup() {
  # Remove only this invocation's known temporary file/directory and lock.
  # Never recursively delete a build tree or an existing artifact.
  if [[ -n "$stage" ]]; then
    rm -f "$stage/archive.zip"
    rmdir "$stage" 2>/dev/null || true
  fi
  rmdir "$lock" 2>/dev/null || true
}
trap cleanup EXIT
check_output_paths
flutter config --machine | python3 -c 'import json,sys; c=json.load(sys.stdin); sys.exit(0 if c.get("build-dir") in (None,"build") else "Non-default Flutter build directory is unsupported")'
# This must be a fresh normal-entrypoint build. Never reuse QA or canonical output.
flutter build macos --release --no-pub --target=lib/main.dart \
  --build-name="$version" --build-number="$build_number" \
  --dart-define=CAVE_POS_BUILD_PURPOSE=offline-customer \
  --dart-define=CAVE_POS_OFFLINE_ACCEPTANCE_SHA256="$acceptance" \
  --dart-define=CAVE_ACCOUNTS_ENABLED=false \
  --dart-define=CAVE_POS_CANONICAL_PROFILE_ENABLED=false \
  --dart-define=CAVE_POS_LEGACY_SHOPS_ENABLED=false \
  --dart-define=CAVE_POS_RESTAURANT_ENABLED=false \
  --dart-define=CAVE_NATIVE_CLOUD_SETUP_ENABLED=false \
  --dart-define=CAVE_POS_QA=false
[[ "$(check_offline)" == "$acceptance" ]] || { echo "Source or acceptance changed during the build." >&2; exit 1; }
python3 - "$app" "$version" "$build_number" <<'CHECK'
import plistlib, sys
from pathlib import Path
app=Path(sys.argv[1])
if not app.is_dir() or app.is_symlink():
    raise SystemExit('Expected a fresh regular POS app bundle')
with (app/'Contents/Info.plist').open('rb') as f:
    info=plistlib.load(f)
if info.get('CFBundleIdentifier')!='technology.cave.pos' or info.get('CFBundleName')!='Cave POS':
    raise SystemExit('Unexpected bundle identity; QA and other products cannot be packaged')
if info.get('CFBundleShortVersionString')!=sys.argv[2] or info.get('CFBundleVersion')!=sys.argv[3]:
    raise SystemExit('Bundle marketing version/build number do not match source')
exe=info.get('CFBundleExecutable')
if exe!='Cave POS' or not (app/'Contents/MacOS'/exe).is_file():
    raise SystemExit('Expected the POS executable')
CHECK
codesign --verify --deep --strict "$app"
architectures=$(lipo -archs "$app/Contents/MacOS/Cave POS")
[[ " $architectures " == *' arm64 '* && " $architectures " == *' x86_64 '* ]] || {
  echo "Expected the reviewed universal macOS build." >&2; exit 1;
}
# Validate output ancestry again before staging on the same filesystem.
python3 - <<'PATHS'
import os, stat
for name in ('build','build/offline-beta'):
    if os.path.lexists(name) and not stat.S_ISDIR(os.lstat(name).st_mode):
        raise SystemExit('Output ancestry changed; no archive published')
PATHS
mkdir -p "$(dirname "$output")"
stage=$(mktemp -d "$(dirname "$output")/.offline-package-XXXXXX")
ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/archive.zip"
[[ -s "$stage/archive.zip" ]] || { echo "Archive was not created." >&2; exit 1; }
unzip -tq "$stage/archive.zip"
[[ "$(check_offline)" == "$acceptance" ]] || { echo "Source or acceptance changed while packaging." >&2; exit 1; }
python3 - "$stage/archive.zip" "$output" <<'PUBLISH'
import os, stat, sys
from pathlib import Path
source, target=map(Path,sys.argv[1:])
for directory in (target.parent.parent,target.parent,source.parent):
    if not stat.S_ISDIR(os.lstat(directory).st_mode):
        raise SystemExit('Output ancestry changed; no archive published')
if not stat.S_ISREG(os.lstat(source).st_mode):
    raise SystemExit('Temporary archive is not a regular file')
# Same-filesystem hard link publishes complete bytes atomically and fails if any
# file, directory, or symlink already owns the destination. Never replace it.
try:
    os.link(source,target,follow_symlinks=False)
except FileExistsError:
    raise SystemExit('Final artifact appeared concurrently; preserved without overwrite')
PUBLISH
shasum -a 256 "$output"
echo "Offline beta artifact: $output"
echo "No website, update feed, deployment, install or paid feature was changed."
echo "Not notarized or signed with an Apple distribution identity by this script; Gatekeeper may block it."
