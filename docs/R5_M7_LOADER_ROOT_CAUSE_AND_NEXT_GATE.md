# M7: executable-entry bug reproduced; Android acceptance still pending

2026-09-30 SGT. This is a source correction and off-device test result, not an
installed fix. User goal remains: original one-star Kirito11001 starts at Level1
for a new account, and the native roster contains only that account's owned
characters. Progressed characters must retain their level and ownership.

## What actually broke

K1 previously worked on Android: one native Kirito, local ID1, but Level70.
That script explicitly leaves DummyDriver's rarity-maximum-plus-20 level alone.
K2's verified Level1 writer never ran successfully in the supplied device tests.
Later K2.1/M6 compiled builds brought back the full dummy roster.

The checked-in K2.1 pipeline used `entry.mjs`. The user-supplied M5 entry is
also `saomd_k1_l1_m5/entry.mjs`. The Frida QuickJS VFS loader selects the first
asset ending in **`.js`**, not `.mjs`. The compiled application entry is skipped;
the first dependency ending in `.js` becomes the executable entry. Therefore
valid VFS magic, presence of K1 text, a matching SHA and passing Node mocks do
NOT establish that K1 executes.

Primary implementation evidence:
https://github.com/frida/frida-gum/blob/17.2.17/bindings/gumjs/gumquickscriptbackend.c
`gum_quick_script_backend_compile_program` selects the first `.js` asset with
`g_str_has_suffix(asset_name, ".js")`.

Actual local Linux x86_64 Gadget 17.2.17, QJS, interaction=script:

| Input | Observed result |
| --- | --- |
| Simple raw script | top-level and `init(early)` messages |
| Same script compiled from `.mjs`, no dependencies | `Malformed package`, no init |
| Same script compiled from `.js` | top-level and `init(early)` messages |
| Prior K2.1 source compiled from `.mjs` | no K1 init, no loader error |
| Identical prior K2.1 source compiled from `.js` | K1 init reached |

The old source bundle's first executable was `/node_modules/@frida/base64-js/index.js`.
The corrected checked source selects `/entry.js`. The application was not being
executed; moving its `init` statements around could not fix entry selection.
This is reproduced for the recovered source and tested runtime. The exact M6
APK/Gadget/config bytes are still required to confirm this against that build.
A separate attempted Linux 17.19.0 smoke crashed in this host before markers;
no compatibility claim is made for that version.

## Corrections

- Legacy entry generation and CI now use `entry.js`.
- `tools/frida_bundle_guard.py` validates byte lengths, module delimiters and
  the **actual selected executable** at packaging AND APK-builder review.
  It rejects a dependency entry even if K1 appears elsewhere in the bundle.
- K1 initialization now precedes optional native and Java setup. The original
  K1 source remains exactly SHA256
  `9e249ea1d9de05f687241ee8d45e9d3212383b650e2fd6fbd5796ce9497f0a34`.
- The preferred M7 raw source keeps those exact K1 bytes as the parent. The
  optional Java/native source is held as a string and evaluated only AFTER
  K1 initialization. Parsing/evaluation errors in that dependency cannot stop
  parent initialization. Optional setup failure never calls K1 dispose.
- Java is bundled as a plain IIFE using locked dependencies in `tools/r5_m7`.
  The actual IIFE was evaluated successfully in real Linux GumJS.
- Previously swallowed asynchronous Java class-hook failure is now forwarded
  as a fixed diagnostic event, without exception text or account data.

## Verification and boundaries

23 Node tests and 6 Python tests passed locally. These cover unchanged K1
filtering, the original protected-writer Level1 gate, dependency syntax and
evaluation failures, native/bridge setup failures, repeated init/disposal,
original-opcode rejection, VFS wrong-entry rejection and payload corruption.
Protected level writes/stat recomputation in these tests are MOCKED, not real
ARM64 execution. A new dedicated CI workflow repeats the tests and the actual
Linux Gadget raw-init/Java-evaluation smoke; its run must be checked separately.

The M7 raw source SHA256 at local smoke time was
`3eea054789fb4ea90a2c66893ca10e1555daad10553a089c610257806e0970be`.
Linux Gadget SHA256:
`f411aaeec8f7d97c6a81b23fea8a8835536f7cbfe302074580b5b4d75d79dd92`.
The smoke reaches K1 init and correctly rejects x86_64 for ARM64 native hooks;
it separately exercises actual Java dependency evaluation. It does not test
Android class hooks, profile authentication, native Level1 or gameplay.

**M7 is still a singleton-starter integration, not the completed N-owned roster.**
The existing gate intentionally rejects count>1 and progressed accounts. Do not
weaken it to hardcode Level1 or silently treat an unverified profile as owned.
Authenticated native factory/hydration/registration for newly earned characters
is still unfinished; original master catalogue records must remain available.
That next stage must preserve authoritative levels, Party and Favourite across
relaunch, including owned Asuna, without importing the 952 dummy characters.

## Concrete next evidence (no reinstall needed)

The relevant two files already exist on the user's PC:

`C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test\saomd_m6_one_install_evidence\before-arm64.apk`

`C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test\saomd_m6_one_install_evidence\after-arm64.apk`

Expected before K1 SHA256 `af6a24925b07c5b9f96c2b15cf68b87bddb06333576176c3015ca329762f5413`;
after M6 SHA256 `29de567dca024090f6abf9c424f60ba5a6b541a7ec5cc8f6ea67bbdcb17a6db3`.
Read-only compare boot-script, Gadget, config and original game ELF in those APKs;
identify the exact Android Gadget/runtime and selected M6 application entry.
No new signed APK has been produced. No install/rollback/device/account/backend
change was performed. M6 remains the last confirmed installed build on 5595.
