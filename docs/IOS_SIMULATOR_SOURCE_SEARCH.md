# SAOMD iPhone Simulator source search

Research date: **7 December 2026, Singapore time**.

No publicly released original SAOMD game-engine source or ready-made, full-game iOS Simulator build was found in the sources examined. This does not establish that no private or unindexed build exists. An experimental ARM64 binary conversion is a separate route worth testing on an Apple silicon Mac. The owner confirmed that their Mac uses an Apple M-series chip.

## Public candidates checked

GitHub repository searches for `SAOMD`, `MemoryDefrag` and `"Memory Defrag"`, and web searches combining the game with `QAGL`, `source code`, `Xcode`, `iOS Simulator` and `Revival`, led to the following relevant candidates.

| Primary source | Published material | Simulator finding |
| --- | --- | --- |
| [ThymechanGH/SAOMDR](https://github.com/ThymechanGH/SAOMDR) | Archived announcement/download website for a modded offline client. | HTML, CSS, images and maintenance data; no native engine project or Simulator build identified. |
| [v1ckxy/SAOMD](https://github.com/v1ckxy/SAOMD) and [MD-ReDive](https://github.com/v1ckxy/MD-ReDive) | Announcement websites for community mods. The [SAOMD help page](https://github.com/v1ckxy/SAOMD/blob/main/help_en.html) describes that mod as unavailable on iOS. | No native client source or Simulator build identified. |
| [ZurielAtr/sao-memory-defrag](https://github.com/ZurielAtr/sao-memory-defrag) | Independent HTML/JavaScript browser rewrite using player-supplied APK assets. Its [README](https://github.com/ZurielAtr/sao-memory-defrag/blob/main/README.md) says development ended on 14 October 2026, with multiplayer unimplemented, animated Town pending and incomplete fidelity. | A partial browser reimplementation, with no original/decompiled client code included; not a native Simulator build of SAOMD_Revive. |
| [demmairo666/saomd](https://github.com/demmairo666/saomd) | A repository containing `saomd1.apk`. | Android package only. |
| [kaiza199829/SAOMD](https://github.com/kaiza199829/SAOMD) | Unity WebGL distribution under `docs/`, including `.unityweb`, WebAssembly and addressable assets. | No native game source or Xcode app project identified. |
| [mclhtay/SAO-MD-](https://github.com/mclhtay/SAO-MD-) | Windows implementation of the gacha component. | Does not supply the full mobile client. |
| [galaxy18/ssbp_saomd](https://github.com/galaxy18/ssbp_saomd) | SpriteStudio conversion and preview tools. | Asset tooling, not a game executable or game-engine source. |
| [ChristianTantay/Memory-Defrag](https://github.com/ChristianTantay/Memory-Defrag) and [RealGNanoo/sword-art-online-memory-defrag](https://github.com/RealGNanoo/sword-art-online-memory-defrag) | A student Unity Windows distribution and a single-page HTML demo, respectively. | Neither provides a native SAOMD Simulator app. |

Asset archives, app packages, reconstructed browser clients and summon calculators do not provide the missing original native game source. The general availability of an engine or middleware used by the game also does not supply its game-specific implementation.

## Local archives checked

The Windows Codex workspace and Downloads audit checked 315 standalone IPA packages, 236 IPA members inside other archives, and 344 loose `QAGL` executables. All 489 identifiable SAOMD app copies targeted physical iPhones; none had an iOS Simulator slice. One older package also carried an ARMv7 device slice. The 61115 Mac source ZIP and Test133–135 source archives contained the restoration bridge and tests. One truncated Test133 archive was only partially readable. No original engine project or Simulator app was found in the inspected contents. The separate `SAOFanGame` Unity project was not the original SAOMD client.

## Experimental binary route

The earlier device-binary audit established that the committed app has no Simulator slice. That limits the supported build, but it does not by itself rule out an experiment that adapts the existing ARM64 executable for an Apple silicon Simulator.

Relevant published techniques and tools are:

- [Simforge](https://github.com/EthanArbuckle/simforge): its [README](https://github.com/EthanArbuckle/simforge/blob/main/README.md) describes converting ARM64 iOS app binaries for Apple silicon simulators, followed by signing and installation. This is a generic technique, not evidence that SAOMD has already worked.
- [Apple's `vtool` source](https://github.com/apple-oss-distributions/cctools/blob/main/misc/vtool.c): supports inspecting and changing Mach-O build-version commands. Platform 7 denotes iOS Simulator.
- [Bogo Giertler's ARM64 dynamic-library experiment](https://bogo.wtf/arm64-to-sim-dylibs.html): demonstrates replacing a device build-version command using available header padding and signing the result. Its success with example libraries does not verify this game's engine or dependencies.
- [Frida 17.24.3 release](https://github.com/frida/frida/releases/tag/17.24.3): supplies the matching `frida-gum-devkit-17.24.3-ios-arm64-simulator.tar.xz`, pinned for the experiment to SHA-256 `cd09cd38534f016f2672865d24f55d500329267b2ca9efd2e7db402f6108f750`.

The experiment compiles the restoration bridge against the `iphonesimulator` SDK and the matching Frida Simulator devkit. It then uses `vtool` on a copied prepared `QAGL` executable, preserves its code sections and graft offsets, updates only the experimental app's platform metadata, and signs a separate Simulator `.app`. The original physical-device build inputs and IPA remain unchanged.

This requires an Apple silicon Mac, full Xcode and an installed ARM64 iOS Simulator runtime. It is not a path for an Intel Simulator. The source-search work was performed on Windows; native Mac compilation, Simulator installation, startup, graphics, audio, downloads and full gameplay remain unverified. Old framework dependencies, missing runtime symbols, ABI differences or the grafted hooks may still prevent the game from running after conversion. A successful build or platform-header check alone is insufficient evidence of playable full-game support.

Use the commands and acceptance checks in the [Mac handoff](IOS_61115_MAC_HANDOFF.md#iphone-simulator-compatibility). Keep accounts and party formations unchanged while testing, and use a separate Simulator test account for gameplay checks.

## Preparation checks completed

- Downloaded the official Simulator Gum archive and verified its 8,379,212-byte size and pinned SHA-256. All 698 ARM64 object files in its static library declared iOS Simulator platform 7.
- Checked the Mac driver's shell syntax, non-Mac refusal, compiler-derivation replacement counts, and paths containing spaces and Unicode.
- Passed nine portable preparation and integrity tests. The released 61115 IPA was copied and checked using simulated platform-load-command changes and synthetic signatures. These fixtures do not execute Apple's `vtool` or `codesign`.
- Confirmed the real app copy retains build 61115, the existing private bundle identifier, two native images and 395 resources. Input IPA and committed release-source hashes remain unchanged.

The Mac-native compiler, platform conversion, signing and Simulator launch are still pending. The generated report deliberately retains `runtime_verified: false` after successful structural checks.
