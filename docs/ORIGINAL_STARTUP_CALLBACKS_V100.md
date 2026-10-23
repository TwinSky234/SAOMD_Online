# Original startup recovery and guarded candidate — 24 October 2026

This checkpoint adds verified resources and a **separate, uninstalled**
first-login candidate. Full original onboarding is not yet restored. Both
installed clients remain V95 Java bases / V97 ARM splits. No account API,
database, app-data, party-member or selected-formation writes were performed.
5595's formation-2 override remains untouched; no override was made for 5555.

## More original resources recovered

The pinned public snapshot `Kitsunejasutin/SAOMD_assets` at
`c89a3fcf0bc4669e44148665f101b0b96d3448ff` provided 437 candidate paths.
Its Git tree is `31d914a1ebc8664d888933569d72b25634cb2fea`.
Git blob size/SHA-1 was checked before testing each payload against the
original build510 manifest's size/MD5. Plain resources were also tested with
the known lossless CCZp encoding; changed-version resources were rejected.

**236 additional main-manifest records** matched. All 236 stored objects were
read back and rechecked, including SHA-256, totaling 3,162,630 record bytes.
Six matches are data files: animation/3, animation/44, bank, bgm,
character_type and se. The other 230 records are images.

Combined recovery now covers:

| Manifest | Bundled | Recovered | Still missing |
| --- | ---: | ---: | ---: |
| Main: 44,385 records | 17,241 | 26,041 | 1,103 |
| Preload: 162 records | 144 | 1 | 17 |

The recovered stores contain 24,633 unique objects / 2,904,871,823 bytes.
The 1,120 missing records comprise 197 packages, 190 data files, 693 images,
18 reduced assets and 22 sprite records. Package and individual records
overlap, so these counts are not a download-byte estimate. Original quest,
stage, drop, reward-content/group and story-content tables remain missing.
The previous 158-resource startup bundle still has 17 missing preload packages.

The new store is `outputs/original-resource-recovery/public`, alongside
`full` and `repacked-packs`. The existing resource mirror accepts all three
stores. No recovered media or private account data is committed to Git.

## Actual startup callback behavior

The pinned build555 ARM64 engine, SHA-256
`16a644657ea2f563145cc84427fdef892720b61f034413e02d61ed23e03de3c6`,
was executed in isolated CPU fixtures. These RVAs do **not** apply to the
original build510 ARMv7 engine. Native listener registration produced eleven
original event-to-callback bindings; see the evidence linked below.

* Successful registration sets InitializeScene state 5. Failure does not.
* Successful name editing advances one local intro step and runs the original
  step dispatcher. Failure displays its error path without advancing.
* Tutorial fetch selects tutorial type 1, checks completion and either proceeds
  to state 14 or requests tutorial start.
* Tutorial-start success for type 1 reaches the original preparation callback
  `0xbed7ac`. That callback asks the asset manager for step-specific resources
  and later dispatches the native intro actions.
* DummyDriver's tutorial-start method is present at `0x12c8340`, reached via
  vtable slot `0x2d8`. It synchronously acknowledges success. It is **not an
  empty callback requiring another fabricated success notification**.

The original dependency-vector builder was also executed for steps 0–7:
steps 0–1 request group IDs 1–3; steps 2–3 request IDs 1–8; steps 4–7 return
an empty vector from this particular builder. These are native group IDs,
not a recovered filename mapping or proof that later scenes need no files.

The original offline tutorial-clear check at `0xfc5510` calls the shared
offline getter at `0xfc553c`, which makes tutorial type 1 return complete
without reading `tutorial_clear_state_1`. This explains one bypass, but is
not proof that repairing that bypass alone restores the entire first login.

The candidate replaces only the callsite instruction `887aef97` with
`00008052` (`mov w0,#0`) for a proven fresh session, then restores it on
finish/abort. The shared offline getter remains unchanged. Actual native
executions prove the candidate reads the saved completion key, returns false
for an uncleared fixture and true for a completed fixture.

`client/experimental/original_first_login.mjs` requires an account-bound
pre-engine observation showing no credential, public identity, native save or
selected-party state, plus authenticated creation of that same enrollment.
Missing or ambiguous observations are rejected. Three regression tests verify
existing-profile rejection, one-callsite changes and restoration, and rejection
of unexpected engines/instructions. The module is **not bundled or activated**;
its live persisted observation producer and serialized native writer still
need implementation and validation.

The native name and tutorial preparation paths deliberately reset GameApi
and DataApi objects. Do not force them over an existing account or Town scene.
Do not globally change the offline getter, synthesize starter ownership, or
set tutorial completion in order to bypass missing resources.

## Validation and remaining integration

21 Python recovery/HTTP/staging regressions and 3 new JavaScript candidate
regressions pass. All 27 native callback/dependency/saved-state executions
and eleven listener registrations passed. These are separate isolated evidence;
event payloads, singleton objects, saved preferences and dispatch sinks are
fixtures, not a live server or Android screen.

Before installation on any account-bearing client, the remaining work is:
persist fresh-profile eligibility before native boot; bind successful
registration/name submission to that account; connect the original asset
manager to verified resource delivery; establish the missing scene dependency
closure; and test interruption/resume, username, downloads and tutorial battles
in a separate empty profile. No live tutorial playthrough is claimed.

Evidence:

* [Combined resource summary](../analysis/saomd240/original-recovery-summary-20261024.json)
* [Public resource readback](../analysis/saomd240/public-resource-readback.json)
* [Native event registrations](../analysis/saomd240/startup-callback-registration.json)
* [Native callback and saved-state executions](../analysis/saomd240/startup-native-callback-checks.json)

Reproduce without touching an emulator or save:

```powershell
python tools/trace_original_startup_callbacks.py ../native-catalog-level-v87.so --output analysis/saomd240/startup-callback-registration.json
python tools/verify_original_startup_callbacks.py ../native-catalog-level-v87.so --output analysis/saomd240/startup-native-callback-checks.json
python -m unittest discover -s tools -p 'test_original*.py' -v
node --test tests/original_first_login.test.mjs
```
