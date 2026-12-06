SAOMD v0.5b R4.1 continuous accessor observer — SOURCE REVIEW ONLY

Continue from codex/personal-backend 2f63fdf45c5c856ab6433cb861aa863d9f35c12c.
The installed device remains v0.5a BASE + R4 ARM64 on 127.0.0.1:5595.
This archive contains source and tests, not an APK or an installer.

Extract INTO the existing SAOMD-BlueStacks-Bridge-Test folder. New file names
preserve the old R4 observer and builder. From that folder run in PowerShell:

node --check .\client\standalone_boot_v05b_r41_continuous.js
node --test .\tests\test_v05b_r41_continuous.test.cjs
python -m unittest discover -s .\tests -p test_standalone_v05b_r41_builder.py

Expected: 13 Node tests and 6 Python tests pass. Send the complete output.
No device connection, token, signed APK, Java or backend access is needed for
these source tests. Node and Python must already be installed.

NEXT CHECKPOINT: local signed-baseline review using the included builder.
This requires the existing v0.5a build directory, CURRENT R4 build directory,
and bridge build bundle with pinned signer.jar and prior helper modules.
Run python -m tools.build_standalone_v05b_r41_probe --help to see arguments.
Use --review-only with --v05a, --r4 and --bundle pointing at those actual folders.
Do not substitute the old v0.4.5 ARM64 folder for --r4.

A later --build-only operation can produce ONE signed ARM64 split in a NEW
output directory. It does not install anything. Signed output has not been
created or verified in this environment. Before any installation: review the
signed report, do a fresh read-only preflight of actual emulator 5595, and get
separate explicit approval for the one-split inherited update.

Read docs/V05B_R41_CONTINUOUS_OBSERVER.md for evidence and limitations.
