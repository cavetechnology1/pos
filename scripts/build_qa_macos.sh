#!/usr/bin/env bash
# Builds only. Never launches, installs, distributes or changes system settings.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/opt/homebrew/opt/ruby/bin:$PATH"
export XCODE_XCCONFIG_FILE="$PWD/macos/Runner/Configs/QA.xcconfig"
python3 - <<'PY'
import os, shutil, subprocess, time, signal
if shutil.disk_usage('.').free < 3*1024**3:
    raise SystemExit('QA build skipped: need 3 GiB starting headroom')
p = subprocess.Popen(['flutter','build','macos','--release','--no-pub',
    '--target=lib/qa_main.dart','--dart-define=CAVE_POS_QA=true'], start_new_session=True)
while p.poll() is None:
    if shutil.disk_usage('.').free < 2*1024**3:
        os.killpg(p.pid,signal.SIGTERM); p.wait()
        raise SystemExit('QA build stopped: preserving 2 GiB reserve')
    time.sleep(2)
raise SystemExit(p.returncode)
PY
