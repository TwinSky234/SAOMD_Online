# SAOMD_Revive

This private repository contains the SAO Memory Defrag restoration source, recovered data, backend functions and migrations, and the build 61115 Mac compilation inputs.

## Build the iPhone app on a Mac

Use Xcode with the iPhoneOS SDK and CPython 3.11 through 3.14.

This builds an IPA for a physical iPhone or iPad. The recovered game executable has no native iPhone Simulator build, and its original engine source is not in this repository. A separate [experimental Apple silicon Simulator path](docs/IOS_61115_MAC_HANDOFF.md#experimental-apple-silicon-simulator-trial) prepares a candidate app by compiling the restoration bridge for Simulator and converting a copy of the game executable. Full-game Simulator playback still needs a Mac test.

~~~bash
git clone https://github.com/TwinSky234/SAOMD_Online.git
cd SAOMD_Online
bash tools/build_ios_61115_macos.sh
~~~

The command creates and verifies an unsigned SAOMD_Revive build 61115 IPA. Its path, size, and SHA-256 are printed at completion. Read the [Mac compilation handoff](docs/IOS_61115_MAC_HANDOFF.md) for prerequisites, source selection, verification, and installation.

The committed release source and prepared app inputs are sufficient for this build. Python packaging dependencies and Frida are fetched from their normal sources during compilation.

## Find the project context

- [Conversation archive and continuation notes](docs/handoff/saomd-conversation/README.md) contains the feature history, questions, user answers, and screenshots.
- [Mac compilation handoff](docs/IOS_61115_MAC_HANDOFF.md) describes how the source becomes the IPA.
- [Project checkout map](docs/REPOSITORY_STATE.md) explains the current source, exact release snapshot, and historical Android branches.

The current development source is in ios/, backend functions and migrations are in supabase/, and recovered catalogs and schemas are in catalog/, fb/, and generated/. The exact 61115 compilation snapshot is in ios/release-reference/61115/. Prepared app inputs and their hashes are in ios/release-inputs/61115/.

The first native Mac compilation and device test remain pending. The supplied packaging inputs were verified against the released IPA contents.
