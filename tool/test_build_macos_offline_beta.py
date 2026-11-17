"""Packager orchestration tests. Fake commands/artifacts, never release acceptance."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SOURCE = Path(__file__).with_name('build-macos-offline-beta.sh')

class OfflineBetaPackagerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='synthetic_pos_packager_')
        self.root = Path(self.tmp.name)
        (self.root / 'tool').mkdir()
        shutil.copyfile(SOURCE, self.root / 'tool' / SOURCE.name)
        (self.root / 'pubspec.yaml').write_text('version: 1.2.3+9\n')
        (self.root / 'website').mkdir()
        (self.root / 'website' / 'sentinel.txt').write_text('must remain unchanged')
        self.bin = self.root / 'fake-bin'
        self.bin.mkdir()
        stub = '''#!/usr/bin/env python3
import json, os, pathlib, plistlib, sys, zipfile
root = pathlib.Path(os.environ['FAKE_ROOT'])
name = pathlib.Path(sys.argv[0]).name
with (root/'calls.jsonl').open('a') as f:
    f.write(json.dumps([name, *sys.argv[1:]])+'\\n')
if name == 'uname':
    print('Darwin')
elif name == 'dart':
    if os.environ.get('FAIL_PREFLIGHT'): sys.exit(2)
    count = root/'preflight-count'
    n = int(count.read_text())+1 if count.exists() else 1
    count.write_text(str(n))
    print(('b' if n > 1 and os.environ.get('CHANGE_PREFLIGHT') else 'a')*64)
elif name == 'flutter':
    if sys.argv[1:] == ['config', '--machine']:
        print(json.dumps({'build-dir':os.environ.get('CUSTOM_BUILD_DIR')})); sys.exit(0)
    if os.environ.get('NOOP_BUILD'): sys.exit(0)
    app=root/'build/macos/Build/Products/Release/Cave POS.app/Contents'
    (app/'MacOS').mkdir(parents=True)
    (app/'MacOS/Cave POS').write_text('synthetic executable, not runnable')
    with (app/'Info.plist').open('wb') as f:
        plistlib.dump({'CFBundleIdentifier':os.environ.get('BUNDLE_ID','technology.cave.pos'), 'CFBundleName':'Cave POS', 'CFBundleExecutable':'Cave POS', 'CFBundleShortVersionString':os.environ.get('BUNDLE_VERSION','1.2.3'), 'CFBundleVersion':os.environ.get('BUNDLE_BUILD','9')},f)
elif name == 'codesign':
    if os.environ.get('FAIL_SIGNATURE'): sys.exit(1)
elif name == 'lipo':
    print(os.environ.get('ARCHITECTURES','arm64 x86_64'))
elif name == 'ditto':
    out=pathlib.Path(sys.argv[-1])
    with zipfile.ZipFile(out,'w') as z:
        z.writestr('SYNTHETIC-ONLY.txt','not a real app')
    if os.environ.get('FAIL_DITTO'): sys.exit(1)
    if os.environ.get('BAD_ARCHIVE'): out.write_bytes(b'invalid')
    if os.environ.get('RACE_FINAL'):
        (root/'build/offline-beta/CavePOS-1.2.3-b9-beta-macos-offline.zip').write_bytes(b'concurrent artifact')
'''
        for command in ['uname', 'dart', 'flutter', 'codesign', 'lipo', 'ditto']:
            file = self.bin / command
            file.write_text(stub)
            file.chmod(0o755)
        self.env = {**os.environ, 'PATH': f'{self.bin}{os.pathsep}{os.environ["PATH"]}',
                    'FAKE_ROOT': str(self.root),
                    'CAVE_POS_OFFLINE_ACCEPTANCE_FILE': str(self.root / 'synthetic-acceptance.json')}
        self.output = self.root / 'build/offline-beta/CavePOS-1.2.3-b9-beta-macos-offline.zip'

    def tearDown(self):
        self.tmp.cleanup()

    def run_packager(self, **overrides):
        return subprocess.run(['bash', str(self.root/'tool'/SOURCE.name)],
                              env={**self.env, **overrides}, capture_output=True, text=True)

    def calls(self):
        log=self.root/'calls.jsonl'
        return [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []

    def test_missing_acceptance_never_builds_or_packages(self):
        result=self.run_packager(CAVE_POS_OFFLINE_ACCEPTANCE_FILE='')
        self.assertNotEqual(result.returncode,0)
        self.assertEqual([x[0] for x in self.calls()],['uname'])
        self.assertFalse(self.output.exists())

    def test_failed_preflight_never_touches_build_or_website(self):
        result=self.run_packager(FAIL_PREFLIGHT='1')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('flutter',[x[0] for x in self.calls()])
        self.assertFalse(self.output.exists())

    def test_fresh_explicit_offline_build_and_local_archive_only(self):
        result=self.run_packager()
        self.assertEqual(result.returncode,0,result.stderr)
        commands=self.calls()
        preflights=[x for x in commands if x[0]=='dart']
        self.assertEqual(len(preflights),3)
        self.assertEqual(preflights[0],preflights[1])
        self.assertEqual(preflights[0],preflights[2])
        self.assertEqual(preflights[0][1:8],['tool/check_offline_release.dart','--accounts-enabled=false','--canonical-profile-enabled=false','--legacy-shops-enabled=false','--restaurant-enabled=false','--qa-enabled=false','--platform=macos'])
        build=next(x for x in commands if x[:2]==['flutter','build'])
        for flag in ['--release','--no-pub','--target=lib/main.dart','--build-name=1.2.3','--build-number=9',
                     '--dart-define=CAVE_POS_BUILD_PURPOSE=offline-customer',
                     '--dart-define=CAVE_POS_OFFLINE_ACCEPTANCE_SHA256='+'a'*64,
                     '--dart-define=CAVE_ACCOUNTS_ENABLED=false',
                     '--dart-define=CAVE_POS_CANONICAL_PROFILE_ENABLED=false',
                     '--dart-define=CAVE_POS_LEGACY_SHOPS_ENABLED=false',
                     '--dart-define=CAVE_POS_RESTAURANT_ENABLED=false',
                     '--dart-define=CAVE_NATIVE_CLOUD_SETUP_ENABLED=false',
                     '--dart-define=CAVE_POS_QA=false']:
            self.assertIn(flag,build)
        self.assertTrue(self.output.exists())
        self.assertIn('Gatekeeper may block',result.stdout)
        self.assertEqual((self.root/'website/sentinel.txt').read_text(),'must remain unchanged')
        self.assertEqual(list((self.root/'website').iterdir()),[self.root/'website/sentinel.txt'])

    def test_changed_preflight_refuses_packaging_after_build(self):
        result=self.run_packager(CHANGE_PREFLIGHT='1')
        self.assertNotEqual(result.returncode,0)
        self.assertIn('flutter',[x[0] for x in self.calls()])
        self.assertNotIn('ditto',[x[0] for x in self.calls()])
        self.assertFalse(self.output.exists())

    def test_failed_signature_refuses_archive(self):
        result=self.run_packager(FAIL_SIGNATURE='1')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])
        self.assertFalse(self.output.exists())

    def test_external_build_override_refuses_any_flutter_command(self):
        result=self.run_packager(XCODE_XCCONFIG_FILE='/synthetic/override')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('flutter',[x[0] for x in self.calls()])

    def test_existing_native_build_is_preserved_without_rebuild(self):
        old=self.root/'build/macos/old-artifact.txt'
        old.parent.mkdir(parents=True)
        old.write_text('preserved')
        result=self.run_packager(NOOP_BUILD='1')
        self.assertNotEqual(result.returncode,0)
        self.assertEqual(old.read_text(),'preserved')
        self.assertNotIn('flutter',[x[0] for x in self.calls()])
        self.assertFalse(self.output.exists())

    def test_successful_noop_build_cannot_package_missing_artifact(self):
        result=self.run_packager(NOOP_BUILD='1')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])
        self.assertFalse(self.output.exists())

    def test_custom_flutter_output_refuses_build(self):
        result=self.run_packager(CUSTOM_BUILD_DIR='elsewhere')
        self.assertNotEqual(result.returncode,0)
        self.assertFalse(any(x[:2]==['flutter','build'] for x in self.calls()))
        self.assertFalse(self.output.exists())

    def test_wrong_product_bundle_refuses_archive(self):
        result=self.run_packager(BUNDLE_ID='technology.cave.pos.qa')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])

    def test_wrong_version_refuses_archive(self):
        result=self.run_packager(BUNDLE_VERSION='9.9.9')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])

    def test_wrong_build_number_refuses_archive(self):
        result=self.run_packager(BUNDLE_BUILD='8')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])

    def test_nonuniversal_executable_refuses_archive(self):
        result=self.run_packager(ARCHITECTURES='arm64')
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('ditto',[x[0] for x in self.calls()])

    def test_symlinked_build_parent_refuses_any_flutter_command(self):
        (self.root/'build').symlink_to(self.root/'website',target_is_directory=True)
        result=self.run_packager()
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('flutter',[x[0] for x in self.calls()])
        self.assertEqual(list((self.root/'website').iterdir()),[self.root/'website/sentinel.txt'])

    def test_symlinked_archive_parent_refuses_any_flutter_command(self):
        (self.root/'build').mkdir()
        (self.root/'build/offline-beta').symlink_to(self.root/'website',target_is_directory=True)
        result=self.run_packager()
        self.assertNotEqual(result.returncode,0)
        self.assertNotIn('flutter',[x[0] for x in self.calls()])

    def test_dangling_final_symlink_is_preserved(self):
        self.output.parent.mkdir(parents=True)
        self.output.symlink_to(self.root/'missing')
        result=self.run_packager()
        self.assertNotEqual(result.returncode,0)
        self.assertTrue(self.output.is_symlink())
        self.assertNotIn('flutter',[x[0] for x in self.calls()])

    def test_failed_archive_write_leaves_no_final_or_staging_file(self):
        result=self.run_packager(FAIL_DITTO='1')
        self.assertNotEqual(result.returncode,0)
        self.assertFalse(self.output.exists())
        self.assertFalse(list(self.output.parent.glob('.offline-package-*')))
        self.assertFalse((self.root/'build/.offline-beta-packager.lock').exists())

    def test_invalid_zip_never_publishes(self):
        result=self.run_packager(BAD_ARCHIVE='1')
        self.assertNotEqual(result.returncode,0)
        self.assertFalse(self.output.exists())

    def test_concurrent_final_is_not_overwritten(self):
        result=self.run_packager(RACE_FINAL='1')
        self.assertNotEqual(result.returncode,0)
        self.assertEqual(self.output.read_bytes(),b'concurrent artifact')

    def test_existing_lock_is_preserved_without_build(self):
        lock=self.root/'build/.offline-beta-packager.lock'
        lock.mkdir(parents=True)
        (lock/'owner').write_text('other invocation')
        result=self.run_packager()
        self.assertNotEqual(result.returncode,0)
        self.assertEqual((lock/'owner').read_text(),'other invocation')
        self.assertNotIn('flutter',[x[0] for x in self.calls()])

    def test_existing_artifact_is_preserved_without_rebuild(self):
        self.output.parent.mkdir(parents=True)
        self.output.write_bytes(b'preserved')
        result=self.run_packager()
        self.assertNotEqual(result.returncode,0)
        self.assertEqual(self.output.read_bytes(),b'preserved')
        self.assertNotIn('flutter',[x[0] for x in self.calls()])

if __name__ == '__main__':
    unittest.main()
