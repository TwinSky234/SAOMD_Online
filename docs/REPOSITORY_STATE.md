# Repository state

The main branch combines the previous main history and asset uploads with the latest restored iOS client, backend source, catalogs, migrations, and conversation handoff.

## Source and build inputs

- ios/ contains the current development source imported from the Windows working project.
- ios/release-reference/61115/ios/ preserves the exact compiler snapshot for the released 61115 baseline.
- ios/release-inputs/61115/ contains the original prepared app inputs required by the Mac packager.
- tools/build_ios_61115_macos.sh compiles the release snapshot and packages the new bridge into the prepared app.
- The historical Android asset packs, extracted archive, and original source files from the earlier main remain in the repository.

The source manifests use exact byte hashes. The .gitattributes files inside the two release directories preserve those bytes across operating systems. The older Extracted.zip is a Git LFS object. The ZIP files under downloads/ use regular Git storage.

## Windows checkouts

The published current iOS working source includes its outstanding client, server, data, and migration changes. Two one-off scripts that select a real player for temporary Scout previews remain local.

The old personal-backend worktree contains an earlier equipment-sale implementation. Its replacement is already in the current source. The quest-material recovery and Android default-scout work are retained on their original branches. Historical Android Mission/Gift and Notice work is preserved as a validated source patch and manifest under docs/historical/android-mission-gift/, with its original base commit recorded.

## Validation

The prior current-source run passed 507 of 509 Node tests. Two mission catalog assertions expect 113 missions while the restored catalog contains 125. The release packager was validated with the known released library and all 398 IPA entries matched the original content.

The native Mac compilation, signing, and device test still need to run on the Mac and iPhone.
