# v0.3 installable build overlay (source delivered in conversation)

The preceding standalone v0.2 is **device verified**: separate BlueStacks `127.0.0.1:5595` reached Town without a PC bridge, embedded Gadget/JS initialized, and public Supabase health returned HTTP 200. The v0.3 build **is not yet assembled or device verified**.

## New overlay

Archive: `SAOMD-Standalone-v0.3-Autoboot-APK-Build-Overlay.zip` (provided as a conversation attachment). SHA-256: `f173174c42d3349e66e6fecf74bca087aa9bac36d48c183f6821706351090013`, size 17,143 bytes.

Source files within the overlay:

- `tools/build_standalone_v03.py`: performs verified diagnostic-input bundle/hash/tool checks, Apktool base decode/rebuild, injects v0.3 smali, preserves the original binary Android manifest and original native game/Gadget payloads, copies all remaining splits and signs/verifies nine APKs.
- `client/standalone_boot_v03.js`: automatically initialized Frida 17 ARM64 native-logging and game-library observation; not an HTTP/authentication transport.
- `android/smali/SaomdStandaloneIdentity.smali` plus `SaomdStandaloneIdentity$CodeToast.smali`: separate Java worker on app start (NOT a Link Start tap). Generates a random 256-bit credential, encrypts with AndroidKeyStore AES-GCM, atomically saves it under `getNoBackupFilesDir()` before HTTPS registration request; relaunch reuses it and verifies the returned public code. A successful new code is briefly displayed in-app using a main-thread Toast. The game's original local-save ID is preserved and not overwritten. No token is embedded or printed.
- `tools/Install-Standalone-v03.ps1`: user-proven nine-split transfer and one Android package-manager session; refuses ports `5575`, `5585`, `5595` and any instance with SAOMD already installed.
- `tests/test_standalone_v03.py` and `docs/STANDALONE_V03_BUILD.md`: source checks, binary AXML preservation, mock five-split build/sign coverage and instructions.

The overlay assumes that `tools/build_standalone_v02.py` and `tools/build_standalone_boot.py` are already present in the user's existing `SAOMD-BlueStacks-Bridge-Test` folder with the **binary-manifest hotfix**, as proved by their successful v0.2 build. It does not replace these or require another 2.7 GiB source download.

**Local checks:** 20 tests passed for v0.1/v0.2/v0.3 helper source and packaging (mock signer/Apktool for the full pipeline). Python compilation, `node --check` and ZIP integrity verification passed. Actual v0.3 smali assembly/signing on Windows **has not been run**, because the full original APK split set exists on the user's computer, not in this workspace.

## Build command

Extract the overlay into the existing helper folder:

```powershell
cd "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test"
python -X utf8 -m tools.build_standalone_v03 `
  --bundle "C:\SAOMD-Bridge-Build" `
  --output "C:\SAOMD-Standalone-Boot-v0.3"
```

Use a **new output directory** for retries. Send the entire PowerShell build output; do not install until signed artifacts are validated. Following a successful build, create a genuinely **new** empty BlueStacks Pie64 instance and identify its actual new ADB serial. Never overwrite the existing working instances.

## Server and interpretation

The additive database migration was applied, separate `saomd-bootstrap` Edge Function deployed, and the user verified the public pilot manifest returns schema 1, revision 0 and zero files. **New player registration is disabled by default** until the operator sets protected server-side enrollment and rate-limit secrets. For an initial v0.3 startup test, `v0.3 installation-credential-created`, `v0.3 manifest-http-200` and `v0.3 enrollment-http-503` (registration gated) can be valid expected results. On a second full app-process start, look for `installation-credential-reused`. Do not activate public enrollment until this proof passes and rate limiting is configured.

This v0.3 pilot does NOT yet hydrate backend-owned player state into the original game, patch the original stock download progress bar, automatically install new asset bundles, or enable Scout draws. The content manifest is currently a read-only HTTP check, while the native content-download route remains a subsequent task. Stable signed update keys are needed for future same-package upgrades without losing app-private identity.
