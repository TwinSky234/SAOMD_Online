import struct
import unittest
from tools.p44869_multiplayer_gate import decode_tbnz,offset_at,patch_native,is_signature

class GateTests(unittest.TestCase):
    def test_actual_branch_semantics(self):
        self.assertEqual(decode_tbnz(0x370018c8,0xc8a338),(8,0,0xc8a650))
    def test_reject_non_branch(self):
        with self.assertRaises(ValueError):decode_tbnz(0xd503201f,0)
    def test_reject_unpinned_native(self):
        for data in [b'',b'\x7fELF\x01\x01',b'\0'*400]:
            with self.subTest(data=data),self.assertRaises(ValueError):patch_native(data)
    def test_elf_file_offset_and_executable_bounds(self):
        image=bytearray(256);image[:6]=b'\x7fELF\x02\x01'
        struct.pack_into('<H',image,18,183);struct.pack_into('<Q',image,32,64)
        struct.pack_into('<HH',image,54,56,1)
        struct.pack_into('<IIQQQQQQ',image,64,1,5,128,0x1000,0,128,128,4096)
        self.assertEqual(offset_at(image,0x1010,4),144)
        for address in [0xfff,0x107e,0x1080]:
            with self.subTest(address=address),self.assertRaises(ValueError):offset_at(image,address,4)
    def test_only_signature_files_are_excluded(self):
        self.assertTrue(is_signature('META-INF/CERT.RSA'))
        self.assertTrue(is_signature('META-INF/MANIFEST.MF'))
        self.assertFalse(is_signature('lib/arm64-v8a/libsaomd_boot.js.so'))
        self.assertFalse(is_signature('META-INF/services/example'))

if __name__=='__main__':unittest.main()
