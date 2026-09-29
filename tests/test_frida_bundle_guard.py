import unittest
from tools.frida_bundle_guard import MAGIC, SEP, validate_frida_entrypoint

APP = b"rpc.exports={}; // r5-k1-one-original-kirito-boot-source-pilot"


def bundle(assets):
    return MAGIC + '\n'.join(f'{len(src)} {name}' for name, src in assets).encode() + SEP + SEP.join(src for _, src in assets)


class FridaEntryTests(unittest.TestCase):
    def test_correct_entry_with_map(self):
        self.assertEqual(validate_frida_entrypoint(bundle([
            ('/entry.js.map', b'{}'), ('/entry.js', APP),
            ('/node_modules/dependency/index.js', b'export {};')
        ])), '/entry.js')

    def test_mjs_silently_selects_dependency(self):
        with self.assertRaisesRegex(ValueError, 'wrong executable entry'):
            validate_frida_entrypoint(bundle([
                ('/entry.mjs', APP), ('/node_modules/dependency/index.js', b'export {};')
            ]))

    def test_mjs_only_has_no_executable(self):
        with self.assertRaises(ValueError):
            validate_frida_entrypoint(bundle([('/entry.mjs', APP)]))

    def test_dependency_before_application(self):
        with self.assertRaises(ValueError):
            validate_frida_entrypoint(bundle([('/dependency.js', b'export {};'), ('/entry.js', APP)]))

    def test_truncated_and_trailing(self):
        data=bundle([('/entry.js', APP)])
        for broken in [data[:-1],data+b'\n',data.replace(str(len(APP)).encode(),b'1',1)]:
            with self.assertRaises(ValueError):validate_frida_entrypoint(broken)

    def test_entry_name_alone_is_not_application_proof(self):
        with self.assertRaises(ValueError):
            validate_frida_entrypoint(bundle([('/entry.js', b'export {};')]))
