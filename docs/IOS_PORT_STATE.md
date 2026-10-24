# iOS hook build state — 25 October 2026 (SGT)

The first diagnostic IPA has been packaged locally from the owner's unchanged
`SAO MD v8.ipa`. It is not the full online restoration and has not been tested
on a physical phone. Target: stock iPhone 17 Pro Max, reported iOS27, iloader
on Windows.

## Completed and checked

- SAOMD workflow and sources pushed to `codex/personal-backend` in this repo.
- Hosted run [40126124966](https://github.com/TwinSky234/SAOMD_Online/actions/runs/40126124966)
  compiled the Windows grafter and ARM64 iPhone dylib successfully.
- The Windows executable ran locally and grafted the two pinned game locations.
  Both patched branches point inside the new `__FRIDA_TEXT0` segment. No Mac is
  required on the owner's PC to prepare these hook locations.
- Adding the native bridge loader left the original code/data section addresses
  and contents unchanged before the two intentional graft patches.
- The packager copies original resources, checks their CRCs/sizes, isolates the
  app identifier, removes stale signatures and emits a checksum manifest.
- No game binary or original IPA was uploaded to GitHub. Small compiled tools
  are retained as prerelease assets in the private SAOMD repo because Actions
  artifact storage was full. Existing artifacts were not deleted.

Pinned original ARM64 executable:
`30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e`.
Prepared executable:
`ef5192299ddd76640bfa9340b2bc847ff91b2212b27b05b47397e7313277d383`.
Hook offsets: StartScene virtual slot98 `0x32a320`, TownScene virtual slot98
`0x140858`, relative to the original Mach-O image base `0x100000000`.

## First phone test

The app is named **SAOMD Hook Test**, identifier `org.saomd.revival.hookprobe`.
iloader must re-sign its unsigned IPA. The native bridge only observes two
callbacks, records attach status and counts first calls; it makes no network
requests and does not write original game save objects.

Look in Files → On My iPhone → SAOMD Hook Test for
`SAOMD-iOS-Diagnostics.json`. Attach result0 means GUM_ATTACH_OK. A positive
startup/town call count is also needed to demonstrate actual callback execution.
Installing, launching and observing both callbacks on the real phone are still
unverified. No simulator result is presented as device verification.

## Remaining online work

Port callback identities and object layouts for startup/tutorial, account
transport/Keychain, progression/rewards, Scout, Mission/Gift/Notice and Town/co-op.
Shared master files match Android for the seven checked catalogs, but this does
not establish native compatibility or missing historical server behavior.
The diagnostic IPA enables none of those online features yet.

## Preservation and repository boundaries

No Android installation, existing player, account slot, currency, inventory or
party formation has been edited. No iPhone database account was created. The
original IPA is unchanged. The original dirty Android development checkout was
left intact; iOS work uses a separate worktree on the user-requested branch.
EstateVision's workflow was a reference only. No EstateVision source change,
remote push, or Actions build was performed for SAOMD.
