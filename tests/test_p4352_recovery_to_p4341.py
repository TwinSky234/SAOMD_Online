import unittest
from pathlib import Path
import tools.build_p4352_recovery_to_p4341 as m

ROOT=Path(__file__).resolve().parents[1]

class P4352RecoveryTests(unittest.TestCase):
    def test_exact_lineage(self):
        self.assertEqual(m.P433_LIB_SHA,"2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958")
        self.assertEqual(m.P420_BOOT_SHA,"f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69")

    def test_recovery_replaces_p4352_with_p4341(self):
        src=Path(m.__file__).read_text(encoding="utf-8")
        self.assertIn("boot.count(BAD_BEGIN)!=1",src)
        self.assertIn("sha(base)!=P420_BOOT_SHA",src)
        self.assertIn("base+GOOD_BEGIN+stable_agent()+GOOD_END",src)
        self.assertIn('"changedPayloadMembers":[BOOT]',src)


    def test_prepare_run_native_uses_separate_stream_reads(self):
        text=(ROOT/"tools"/"m8"/"Prepare-SAOMD-P4.35.2-Crash-Recovery.ps1").read_text(encoding="utf-8")
        self.assertIn("$stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue",text)
        self.assertIn("$stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue",text)
        self.assertIn("@($stdoutText,$stderrText)",text)
        self.assertNotIn("@(Get-Content $o -Raw -ErrorAction SilentlyContinue,Get-Content",text)

    def test_powershell_exists(self):
        for name in (
            "Prepare-SAOMD-P4.35.2-Crash-Recovery.ps1",
            "Install-SAOMD-P4.35.2-Crash-Recovery.ps1",
        ):
            self.assertTrue((ROOT/"tools"/"m8"/name).is_file())

if __name__=="__main__":
    unittest.main()
