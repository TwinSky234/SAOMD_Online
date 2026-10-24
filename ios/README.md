# Stock iOS bootstrap — AI-assisted implementation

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

The workflow is in the SAOMD repository on `codex/personal-backend`. Its hosted
Mac build approach follows the owner's existing iOS workflow; EstateVision code
and its installed app are not changed.
