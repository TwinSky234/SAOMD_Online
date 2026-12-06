# Stock iOS bootstrap — AI-assisted implementation

**Probe1 phone result:** the game opens/plays, but both hooks returned -4 and
never ran. Windows Gum's 24-byte graft records do not match iOS Gum's packed
20-byte reader. The packager now normalizes both table records and trampoline
literal references using `tools/normalize_ios_graft.py`. A bare invocation of
the Windows executable alone is insufficient for iPhone-compatible output.
See `docs/IOS_PORT_STATE.md` for the actual ARM64 regression evidence.
Probe2 is the replacement candidate and still requires phone validation.

The `SAOMD iOS hook toolchain` workflow compiles two pieces without receiving
the original IPA, game binaries, Apple credentials, backend tokens or account data:

- A Windows x64 executable wrapping upstream GumDarwinGrafter. It prepares only
  explicitly named offsets in a supplied ARM64 Mach-O working copy.
- An ARM64 iPhone dylib that attaches two observation-only native listeners with
  required code signing. It has no network transport and changes no game saves.

Frida 17.24.3 devkits are pinned by SHA256 in the workflow/scripts.
The iPhone bridge targets the provided 3.0.3/build609 executable only:
SHA256 `30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e`.
Offsets 0x32a320 and 0x140858 correspond to virtual slot98 of StartScene and
TownScene, recovered through RTTI. Callback arguments and return values are
not inspected or changed.

This is a bootstrap probe, not the Android online restoration port. It must be
packaged under a separate app identifier, re-signed through the owner's iloader
setup and checked on the real phone before any online account is created.
`Documents/SAOMD-iOS-Diagnostics.json` records attach results and first calls.
A successful compile does not verify installation, runtime hooking or online play.

The first successful hosted build is run `40126124966`, commit `0074073`.
Actions artifact storage was full, so the workflow retains the small tools as
prerelease assets in this private SAOMD repository. No old artifacts were deleted.
Windows executable SHA256:
`a65241bbeaff88a03b56c52837033ca7517e9378384b0f15d1d294cd40a5fe3e`.
iPhone dylib SHA256:
`cb315a419c6d7c7d24a18ff8ad39e68603a03737bdbe5b1e4582dc1a6c7f5cf5`.

The Windows executable has now successfully grafted the actual pinned ARM64
game working copy on Windows. Both branches were checked independently to land
inside `__FRIDA_TEXT0`; the original text/data sections remained identical before
grafting when adding the dylib loader command. That check established branch
placement only; the later probe1 phone test exposed the record-layout mismatch.

`tools/build_ios_hook_probe.py` packages the original local IPA with the compiled
bridge and Windows tool. It checks source hashes, section preservation, graft
branches, bundle identity isolation, all copied resource CRCs/sizes and native
payload hashes. It preserves the source archive, strips stale signatures, sets
the test bundle ID to `org.saomd.revival.hookprobe`, and emits an unsigned IPA
plus a manifest. iloader must sign that IPA; no Apple credentials are embedded.

On the iPhone, launch **SAOMD Hook Test**. In Files → On My iPhone → SAOMD Hook
Test, `SAOMD-iOS-Diagnostics.json` should report `startup_attach: 0` and
`town_attach: 0` (GUM_ATTACH_OK). A positive `startup_calls` or `town_calls` also
proves an observed original callback actually ran. An attach success without
observed calls is not sufficient to claim the whole runtime path works. This
probe remains offline and cannot test multiplayer, missions or Scout delivery.

The workflow is in the SAOMD repository on `codex/personal-backend`. Its hosted
Mac build approach follows the owner's existing iOS workflow; EstateVision code
and its installed app are not changed.
