# iOS macOS build host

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
