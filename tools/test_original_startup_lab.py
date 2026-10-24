import hashlib,json,re,unittest
from build_first_login_native import restore_original_tutorial_scout,restore_registered_scout_wallet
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
        guard="if (info.type !== 2) throw Error('only explicit normal character-banner type 2 is supported');"
        image="if(!path.startsWith('/sdcard/Android/data/com.bandainamcoent.saomdeu/files/')) throw Error('Invalid dynamic Scout banner image');"
        formation=' function normalizeGameApi(gameApi,source){\noriginalBody();\n }'
        boot = ('before('+json.dumps(guard)+','+json.dumps(module)+','+json.dumps(image)+','+json.dumps(formation)+');after').encode()
        changed = restore_original_tutorial_scout(boot).decode()
        self.assertTrue(changed.startswith('before('))
        self.assertIn('SAOMDTutorialScoutEnabled',changed)
        self.assertTrue(changed.endswith(');after'))
        parts=json.loads('['+changed[len('before('):-len(');after')]+']');patched=parts[1]
        self.assertIn('clientId === 4005',parts[2])
        self.assertIn('SAOMDTutorialScout.ensureOwners(gameApi);',parts[3])
        self.assertIn('originalBody();',parts[3])
        self.assertEqual(patched.count('requestType === 4'),1)
        self.assertIn('originalTutorialList(api, requestType);',patched)
        self.assertTrue(patched.startswith('prefix\n'))
        self.assertTrue(patched.endswith('suffix'))
        self.assertEqual(patched.count('route === 4'),1)
        self.assertIn('originalTutorialDraw(api, masterLotteryId, countType, route, step, other, numbers);',patched)
        with self.assertRaises(ValueError):restore_original_tutorial_scout(b'"no Scout module"')
        with self.assertRaises(ValueError):restore_original_tutorial_scout(('['+json.dumps(module)+','+json.dumps(module)+']').encode())

    def test_wallet_patch_preserves_unrelated_modules_and_rejects_ambiguous_sources(self):
        module="Registered Scout readonly preview failed\n  function balance(api,value){\napi.add(0x620).writeS32(value);\n}\nreturn ready&&wallets.has(returnAddress.sub(base).toInt32());"
        boot=('before('+json.dumps(module)+','+json.dumps('unrelated-wallet')+');after').encode()
        patched=restore_registered_scout_wallet(boot).decode()
        parts=json.loads('['+patched[len('before('):-len(');after')]+']')
        self.assertEqual(parts[1],'unrelated-wallet')
        self.assertIn('setDiamondBalance(api,value);',parts[0])
        self.assertNotIn('writeS32(value)',parts[0])
        self.assertIn('return !disposed&&walletVerified&&wallets.has',parts[0])
        self.assertIn('walletVerified=true;setDiamondBalance(api,value);',parts[0])
        with self.assertRaises(ValueError):restore_registered_scout_wallet(b'"missing"')
        with self.assertRaises(ValueError):restore_registered_scout_wallet(('['+json.dumps(module)+','+json.dumps(module)+']').encode())

    def test_selected_master_names_and_observed_fallbacks_are_served(self):
        prefix='/assets/en/4f5ab2ef33f630e93a8adf3f0631f035/'
        for field in ['f001','f002']:
            self.assertIn(prefix+self.lab['entry'][field]+'.manifest',self.lab['routes'])
        self.assertIn(prefix+'version.manifest',self.lab['routes'])
        self.assertIn('/assets/en/preload_package/4f5ab2ef33f630e93a8adf3f0631f035/version.manifest',self.lab['routes'])

if __name__=='__main__':unittest.main()
