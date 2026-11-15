#!/usr/bin/env python3
"""SIGKILL owned Flutter fixture groups using fake SQLite data only.
Not hardware power-loss or native GUI qualification. Mid-transaction rollback
is separately covered by sale_recovery_test.dart's SQLite ABORT test.
"""
import os
from pathlib import Path
import secrets
import signal
import subprocess
import tempfile
import time

REPO = Path(__file__).resolve().parent.parent
FLUTTER = '/opt/homebrew/bin/flutter'
COMMAND = [FLUTTER, 'test', '--no-pub', '--concurrency=1',
           'test/sale_recovery_crash_fixture_test.dart']


def stop_owned(proc):
    # start_new_session gives this child its own process group. Never target
    # unrelated Flutter/GUI processes or search processes by name.
    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    proc.wait(timeout=15)


def phase(kind):
    with tempfile.TemporaryDirectory(prefix='cave_pos_powercut_') as directory:
        root = Path(directory).resolve()
        nonce = secrets.token_hex(32)
        (root / '.fixture-owner').write_text(nonce)
        env = dict(os.environ, CAVE_RECOVERY_CRASH_ROOT=str(root),
                   CAVE_RECOVERY_CRASH_NONCE=nonce,
                   CAVE_RECOVERY_CRASH_MODE='write-' + kind)
        with (root / 'writer.log').open('w+') as log:
            proc = subprocess.Popen(COMMAND, cwd=REPO, env=env, stdout=log,
                                    stderr=subprocess.STDOUT, start_new_session=True)
            try:
                deadline = time.monotonic() + 120
                while not (root / 'ready').exists():
                    if proc.poll() is not None or time.monotonic() > deadline:
                        log.seek(0)
                        raise RuntimeError('Writer failed or timed out:\n' + log.read())
                    time.sleep(0.1)
                if (root / 'ready').read_text() != nonce:
                    raise RuntimeError('Wrong ready marker')
            finally:
                stop_owned(proc)
        if proc.returncode != -signal.SIGKILL:
            raise RuntimeError('Writer was not terminated with SIGKILL')
        env['CAVE_RECOVERY_CRASH_MODE'] = 'verify-' + kind
        # Verification also owns its process group so timeout cannot orphan it.
        verifier = subprocess.Popen(COMMAND, cwd=REPO, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, start_new_session=True)
        try:
            output, _ = verifier.communicate(timeout=120)
        except BaseException:
            stop_owned(verifier)
            raise
        if verifier.returncode:
            raise RuntimeError(output)
        print(f'PASS {kind}: actual SIGKILL, reopen, fake-data invariants', flush=True)


if __name__ == '__main__':
    for case in ('uncertain', 'committed'):
        phase(case)
    print('No hardware power loss, native GUI, or live payment claim.')
