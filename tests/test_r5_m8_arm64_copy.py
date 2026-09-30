import hashlib
import tempfile
import unittest
import zipfile
from pathlib import Path

from tools.build_r5_m8_arm64_copy import BOOT,prepare_copy,sha

K1=b"/* pinned K1 */\n"
AGENT=K1+b"""
globalThis.SAOMDR5RegisteredScoutMode=true;
requestAsync('init');requestAsync('draw');
acknowledgeAfterOriginalNativeReadbackAsync();
Gateway.submitAckAsync();
SAOMDR5ScoutNativeReadbackConsumer;
SAOMDM8ScoutInstaller;
one-time-extra-dex-with-live-catalogue;
original-scout-default-list-installed-server-charged-switch;
"""

class M8Arm64CopyTests(unittest.TestCase):
    def fixture(self,root):
        apk=root/"r5.apk";agent=root/"agent.js";k1=root/"k1.js"
        members={
            "AndroidManifest.xml":b"manifest",
            "lib/arm64-v8a/libcocos2dcpp.so":b"native",
            "lib/arm64-v8a/libsaomd_gadget.so":b"gadget",
            "lib/arm64-v8a/libsaomd_gadget.config.so":b"config",
            BOOT:b"old",
            "META-INF/ANDROIDD.SF":b"sf",
            "META-INF/ANDROIDD.RSA":b"rsa",
            "META-INF/MANIFEST.MF":b"mf",
        }
        with zipfile.ZipFile(apk,"w") as z:
            for name,data in members.items(): z.writestr(name,data)
        agent.write_bytes(AGENT);k1.write_bytes(K1)
        return apk,agent,k1,members

    def test_fixture_copy_changes_only_boot_and_drops_stale_signatures(self):
        import tools.build_r5_m8_arm64_copy as mod
        old=mod.K1_SOURCE_SHA256
        mod.K1_SOURCE_SHA256=hashlib.sha256(K1).hexdigest()
        try:
            with tempfile.TemporaryDirectory() as td:
                root=Path(td);apk,agent,k1,members=self.fixture(root)
                out=root/"out.apk"
                report=prepare_copy(apk,agent,k1,out,test_fixture=True)
                self.assertFalse(report["signed"])
                with zipfile.ZipFile(out) as z:
                    self.assertEqual(z.read(BOOT),AGENT)
                    for name,data in members.items():
                        if name.startswith("META-INF/"): self.assertNotIn(name,z.namelist())
                        elif name!=BOOT: self.assertEqual(z.read(name),data)
        finally:
            mod.K1_SOURCE_SHA256=old

    def test_rejects_vfs_agent_and_existing_output(self):
        import tools.build_r5_m8_arm64_copy as mod
        old=mod.K1_SOURCE_SHA256
        mod.K1_SOURCE_SHA256=hashlib.sha256(K1).hexdigest()
        try:
            with tempfile.TemporaryDirectory() as td:
                root=Path(td);apk,agent,k1,_=self.fixture(root)
                agent.write_bytes("📦bad".encode())
                with self.assertRaisesRegex(ValueError,"raw Frida"):
                    prepare_copy(apk,agent,k1,root/"out.apk",test_fixture=True)
        finally:
            mod.K1_SOURCE_SHA256=old

if __name__=="__main__":
    unittest.main()
