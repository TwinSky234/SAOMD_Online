# iOS macOS build host

## 31October2026 account update

Latest: the new account connection is confirmed. Created private build-only
repository `hihi9999yty-oss/saomd-ios-build` through its signed-in browser. This
chat's existing connector credentials still cannot read that private repository,
so the pinned workflow, source ZIP and manifest were uploaded using the browser.
Build41188783468/job124501069034 succeeded in2m43s. Canonical source6c115b5
compiled, native tests passed and the ARM64 library linked. Downloaded library
and its51-hook manifest hashes agree; actual Gum reader/trampoline checks pass.
Test25 thin IPA60927 is packaged locally at15,663,635bytes. Nothing is installed
on the phone. See ios-test25-build-evidence.json. The prior pending-connection
description below is historical and superseded by this successful build.

The user authorized `hihi9999yty-oss` as the new build host. Chrome is signed in
to that account. The GitHub connector currently exposes only the older accounts;
no accessible repository under the new owner was returned. A request to connect
the new GitHub account in Codex is pending. No persistent access, token, private
repository, workflow upload or build run has been created for that account yet.
Keep canonical changes in TwinSky234/SAOMD_Online. Use the same minimal iOS-only
source export described below once authenticated build access is available.
Do not upload the original IPA, resources, account saves or server credentials.

Canonical source stays in `TwinSky234/SAOMD_Online`, branch
`codex/personal-backend`. The owner authorized `beatercafe` as an alternative
GitHub account for compilation on 26 October 2026 (SGT).

The private repository `beatercafe/saomd-ios-build` is a build-only host. It
contains an exported `ios/` source ZIP, a source/hash manifest and the workflow.
No original IPA, native game executable, recovered game assets, player save,
backend bearer credential or Apple signing identity is uploaded.

Export a committed source revision from the canonical checkout:

```powershell
python tools/export_ios_build_input.py --revision COMMIT --out NEW_DIRECTORY
```

Upload the resulting two files into the build host. Dispatch `ios-build.yml`
with the manifest's exact `source_commit` and `archive_sha256` inputs. The job
also supports a push updating `saomd-ios-source.zip` on main. For that route,
update the workflow's default/fallback commit and hash in the same atomic
commit as the ZIP and manifest. Use a conditional branch update against the
previous head; preserve unrelated tree entries. The job checks both pins
before extraction. Windows `core.autocrlf` must be disabled during
export; a default Windows `git archive` converted the shell script to CRLF even
though its committed blob used LF. The export tool rejects CRLF shell inputs.

The workflow runs `ios/build-bridge.sh` on `macos-latest`, executes the synthetic
native/Foundation tests and links the ARM64 device library. Small outputs and
test evidence are retained in private prereleases tagged
`ios-source-build-RUN_ID`. A prerelease can contain diagnostics from a failed
build, so verify the Actions conclusion and library manifest before packaging.

Early build failures identified and fixed a Darwin mixed-`auto` declaration in
`NativeQuestProgress.hpp` and missing C linkage on the request-contract helpers.
The latter now has a host test that links an Objective-C++ caller against a
separately compiled Objective-C implementation.

Compilation is separate from feature activation. The current bridge still
attaches observation hooks only. A successful source build does not establish
online startup, a real Scout draw, live co-op or an installable feature update.
