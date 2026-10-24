import hashlib,json,re,unittest
from build_first_login_native import restore_original_tutorial_scout
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

class LabReleaseTests(unittest.TestCase):
    def setUp(self):
        folder=ROOT/'supabase/functions/saomd-original-assets'
        self.lab=json.loads((folder/'lab-release.json').read_text())
        self.catalog=json.loads((folder/'catalog.json').read_text())

    def test_never_claims_complete_or_official_release(self):
        self.assertFalse(self.lab['official_release'])
        self.assertFalse(self.lab['complete_tutorial'])
        self.assertEqual(self.lab['entry']['f000'],'3/0')
        self.assertFalse(self.catalog['complete_native_release'])

    def test_only_exact_catalogued_payloads_can_be_advertised(self):
        expected={r['logical_path']:r for r in self.catalog['files']}
        seen=set()
        for path,raw in self.lab['routes'].items():
            body=json.loads(raw)
            self.assertEqual(body['version'],'3.0.2')
            self.assertFalse(body['saomdRestoration']['complete_tutorial'])
            self.assertNotIn('players',body)
            self.assertNotIn('diamonds',body)
            for logical,meta in body['assets'].items():
                self.assertIn(logical,expected)
                self.assertEqual((meta['size'],meta['md5']),(expected[logical]['byte_size'],expected[logical]['md5']))
                self.assertIn('/assets/en/'+meta['path'],expected[logical]['aliases'])
                seen.add(logical)
            filename=path.rsplit('/',1)[-1]
            if re.fullmatch('[0-9a-f]{32}\\.manifest',filename):
                self.assertEqual(filename[:-9],hashlib.md5(raw.encode()).hexdigest())
        self.assertEqual(seen,set(expected))

    def test_embedded_scout_patch_preserves_other_modules(self):
        module = "prefix\n      replace(0xdecce0, new NativeCallback((api, requestType) => {\nscout-list-hook-enter\n      replace(0xded2d8, new NativeCallback((api, masterLotteryId, countType, route, step, other, numbers) => {\nsuffix"
        boot = ('before('+json.dumps('unrelated')+','+json.dumps(module)+');after').encode()
        changed = restore_original_tutorial_scout(boot).decode()
        self.assertTrue(changed.startswith('before('+json.dumps('unrelated')+','))
        self.assertTrue(changed.endswith(');after'))
        patched=json.loads(changed[len('before('+json.dumps('unrelated')+','):-len(');after')])
        self.assertEqual(patched.count('requestType === 4'),1)
        self.assertIn('originalTutorialList(api, requestType);',patched)
        self.assertTrue(patched.startswith('prefix\n'))
        self.assertTrue(patched.endswith('suffix'))
        self.assertEqual(patched.count('route === 4'),1)
        self.assertIn('originalTutorialDraw(api, masterLotteryId, countType, route, step, other, numbers);',patched)
        with self.assertRaises(ValueError):restore_original_tutorial_scout(b'"no Scout module"')
        with self.assertRaises(ValueError):restore_original_tutorial_scout(('['+json.dumps(module)+','+json.dumps(module)+']').encode())

    def test_selected_master_names_and_observed_fallbacks_are_served(self):
        prefix='/assets/en/4f5ab2ef33f630e93a8adf3f0631f035/'
        for field in ['f001','f002']:
            self.assertIn(prefix+self.lab['entry'][field]+'.manifest',self.lab['routes'])
        self.assertIn(prefix+'version.manifest',self.lab['routes'])
        self.assertIn('/assets/en/preload_package/4f5ab2ef33f630e93a8adf3f0631f035/version.manifest',self.lab['routes'])

if __name__=='__main__':unittest.main()
