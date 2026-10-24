# Original startup asset hosting — V110

The original downloader is **not fixed end to end**. The isolated V109 test
rendered Name Entry and displayed P100057. This change supplies an actual
Supabase asset host and a tested, fresh-profile-only native URL adapter. It does
not claim name submission, download UI operation or tutorial completion.

## Diagnosis

The native URL remains `https://assets-defrag-gl.gree.net/assets/`. Before this
change, the project's Storage bucket and published bootstrap release inventories
were both empty. The existing banner/content service is separate from Storage;
this finding does not mean those existing services were missing.

There is also a concrete metadata failure before downloader creation. Build555
copies the observed `3.0.2` selector, splits it at dots (0x1053e4c), joins the first
two components with `/`, and looks up `3/0` (0x1054004 → 0x1054dc4). The recovered
reference master only contains 1/40–1/42 and 2/0–2/6. A null lookup takes the
false-return branch at 0x1054068; the caller emits P100057 when initialization
returns false. Changing the base URL alone cannot resolve that branch.

[Pinned disassembly and decoded-key evidence](../analysis/saomd240/asset-init-v110.json)
is reproducible with `tools/audit_original_asset_init.py`. This is static
control-flow evidence combined with V109's live selector observation, not a new
Android trace. No arbitrary row or success callback was substituted. Native code
selects f001 for mode 2 and f002 for mode 1 (preload); their complete server-side
release semantics still need validation before generating replacement metadata.

## Hosted subset and delivery verification

Public catalog:

https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-original-assets/catalog

New public Storage bucket: `saomd-original-startup`, maximum object size 8 MiB.
It contains **13 objects / 2,252,808 bytes**, comprising the declared original
Name Entry and download UI layouts, textures, atlases and fonts. Source bytes
match the supplied 2.4.0 manifests by size/MD5 and recorded SHA-256; compressed
files are not silently replaced with decoded bytes. Immutable object keys use
`build510-startup-v1/<sha256>`. This is a startup subset, not a full release.

The Edge Function accepts only catalog-listed original URL aliases beneath
`/assets/en/`, forwards HTTP range/conditional headers to Storage, and returns
404 for absent content. All 13 files passed full byte-for-byte downloads and
206 range checks (`bytes=1-17`, including exact Content-Range). Unknown paths
returned 404 and unauthenticated uploads returned 401. SQL readback confirmed
the object count and byte total. No bootstrap release was published.

Imports used a short-lived, hashed token and a fixed SHA/size allowlist. Objects
were written through the Storage API with upsert disabled. Deployment version 3
disables importing entirely; the previous valid token then returned 401. No
service key or account credential is included in the client/catalog. Public
asset retrieval is intentional; uploads use server credentials and the separate
import guard. Existing account APIs, database schema and account rows were not
modified. No paid plan was selected.

[Delivery evidence](../analysis/saomd240/cloud-delivery-v110.json).

## Native adapter and deployment boundary

`sl_asset_base` returns the new public base only after the existing persisted
fresh-enrollment proof, resource root and native file functions are ready.
Existing/ineligible profiles receive their original pointer. The runtime
adapter replaces the checked MOV at **0x1053b74**, preserves LR/SP, and updates
x0/x20 before the original string length/copy. It does not overwrite a global
URL, GOT, identity, party or formation. The three earlier startup redirects
remain guarded by exact original instructions; a mismatch rejects all patches.

Compiled ARM64 selector and thunk checks passed in isolated Unicorn memory,
including existing-profile fallback and revoked/malformed eligibility. JS tests
check all four callsites and the emitted register-save instructions. The staged
ARM split changes only the boot script and frame bridge; the engine/Gadget
payloads remain unchanged on disk. This is not an Android runtime certification.

Candidate: `outputs/mumu-first-login-v110/arm64-candidate.apk`, unsigned SHA-256
`df34b2f81008f6268a969eb447c0bba07b4e4f221c7a2e5a051690246ff0e2f4`.
Compiled bridge SHA-256:
`da3fb048270a9253305cf1321bf64a3c90b0b389d315b39b313007b9d03e93ff`.
**No APK was installed or launched this turn.** MuMu remains on stable V95/V97,
owner user 0 selected; isolated user 10 is retained. BlueStacks 5595 was
unavailable for a new formation hash readback; no file/data write was attempted.
Its last verified formation-2 hash remains recorded in the V109 checkpoint.

## Remaining work

Recover or construct explicitly version-compatible release metadata from the
verified native contract, then test actual manifest/resource downloads on MuMu
user 10. Do not globally change the content selector or reuse an arbitrary 2.x
row for build555. Original story tables remain missing (1,102 main and 17 preload
records unresolved overall). The supplemental 2.6 story files have different
identities and cannot be called exact 2.4.0 tutorial recoveries. Keep name
submission, tutorial dispatch and completion writes disabled until their
dependencies and original callbacks are verified.

Validation: 27 original Python regressions, 13 combined startup/asset JavaScript
checks, compiled ARM64 boundary/thunk checks, and 13 live full/range download
checks. New Storage HTTP behavior was verified against current Supabase docs;
the initial missing-bucket HTTP 400/JSON-404 response was handled before import.
