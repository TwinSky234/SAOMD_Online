"""Pure source/archive checks for R4; never signs, runs ADB or reaches a device."""
from __future__ import annotations
import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile

ROOT=Path(__file__).resolve().parents[1]
MODULE=ROOT/'tools'/'build_standalone_v05b_r41_probe.py'
spec=importlib.util.spec_from_file_location('v05b_r4_builder',MODULE)
mod=importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
AGENT=(ROOT/'client'/'standalone_boot_v05b_r41_continuous.js').read_bytes()
SCRIPT='assets/frida-agent.js'
PRESERVE=('lib/arm64-v8a/libcocos2dcpp.so','lib/arm64-v8a/libfrida-gadget.so',
          'assets/frida.config','AndroidManifest.xml')

class R4SourceTests(unittest.TestCase):
    def test_agent_passes_read_only_source_guard(self):
        self.assertEqual(len(mod.check_agent(AGENT)),64)
        text=AGENT.decode()
        self.assertEqual(text.count('Interceptor.attach('),1)
        for banned in mod.BANNED:self.assertNotIn(banned,AGENT)
        self.assertEqual(mod.BASE_SHA,'9bdc021c1cb10e77a7bce4ed4f843ff1880eb961daf7e930828dfb232d5fb36b')
        self.assertEqual(mod.PREVIOUS_ARM_SHA,'ac06c532f70a1e8964dc1e0a86d41983b69ccebd4498a9dc53896d56abfe8487')
    def test_banned_write_or_multiple_interceptors_rejected(self):
        for mutation in (AGENT+b'\nInterceptor.replace(',AGENT+b'\nMemory.protect(',
                         AGENT+b'\nInterceptor.attach(',AGENT.replace(b'MAX_TOTAL_CALLS=120000',b'MAX_TOTAL_CALLS=1200000')):
            with self.assertRaises(ValueError):mod.check_agent(mutation)
    def original(self,path,script=b"const VERSION='0.5b-r4'; // native-reader-burst-finished"):
        with zipfile.ZipFile(path,'w') as z:
            z.writestr(SCRIPT,script)
            for p in PRESERVE:z.writestr(p,(p+' preserved').encode())
            z.writestr('assets/other.dat',b'unchanged bytes')
            z.writestr('META-INF/CERT.RSA',b'old signature')
    def test_staged_split_exactly_one_script_changed_and_signature_removed(self):
        with tempfile.TemporaryDirectory() as d:
            old=Path(d)/'old.apk';new=Path(d)/'new.apk';self.original(old)
            mod.stage_one_arm64(old,new,AGENT,SCRIPT,PRESERVE)
            with zipfile.ZipFile(old) as a,zipfile.ZipFile(new) as b:
                self.assertEqual(b.testzip(),None)
                self.assertEqual(b.read(SCRIPT),AGENT)
                self.assertNotIn('META-INF/CERT.RSA',b.namelist())
                before={x for x in a.namelist() if not x.startswith('META-INF/')}
                self.assertEqual(set(b.namelist()),before)
                for n in before-{SCRIPT}:self.assertEqual(a.read(n),b.read(n))
            with self.assertRaises(FileExistsError):mod.stage_one_arm64(old,new,AGENT,SCRIPT,PRESERVE)
    def test_unexpected_previous_agent_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            old=Path(d)/'old.apk';new=Path(d)/'new.apk';self.original(old,script=b'unknown script')
            with self.assertRaisesRegex(ValueError,'previous R4 candidate'):
                mod.stage_one_arm64(old,new,AGENT,SCRIPT,PRESERVE)
    def test_missing_mandatory_original_asset_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            old=Path(d)/'old.apk';new=Path(d)/'new.apk';self.original(old)
            with self.assertRaises(ValueError):mod.stage_one_arm64(old,new,AGENT,SCRIPT,PRESERVE+('missing.dat',))
    def test_all_paths_are_build_only_without_adb_installer(self):
        source=MODULE.read_text('utf8')
        self.assertNotIn('install-multiple',source)
        self.assertNotIn('pm uninstall',source.replace("b'pm uninstall'",''))
        self.assertNotIn('adb -s',source)
        self.assertIn('--review-only',source);self.assertIn('--build-only',source)
        self.assertIn('if output.exists():raise FileExistsError',source)

if __name__=='__main__':unittest.main()
