# Experimental native party frame bridge

This is an unintegrated development experiment for the fingerprinted P4.48.69 ARM64 build. It is **not a multiplayer restoration or a release**.

Both original 2.4.0 ARMv7 and offline ARM64 images retain the PartyNetwork update at virtual slot 31. The original is Thumb 0x698099; P4.48.69 is 0xc9d434. The failed V7 game test did not observe that update or Photon service. V6 manually called complex game updates through Frida and reached Photon lobby, but subsequently faulted in BlueStacks libhoudini. The exact fault cause remains unknown.

This component tests whether a direct compiled ARM64 call can provide the missing update without the JavaScript-to-native call used in V6. That hypothesis has not been validated with the game. It does not locate or restore the original scheduler.

The intended wrapper forwards the original render arguments, derives a bounded monotonic delta, enables and connects once, and calls the supplied original update only after an explicitly requested Party owner passes its vtable check. An observer suppresses the bridge's extra update when the original frame already updated that owner. Destruction must retire the owner. The wrapper assumes render, update observation and destruction are serialized by the game GL thread; this is a required integration check, not a proven lifetime guarantee. No game address is embedded in the C component.

The optional `--native-tick` builder path packages this library and experimental installer. V8 attempted `Module.load` before replacing render, and the game crashed during startup inside libhoudini, before `st_configure` logged. The game was immediately rolled back and its original split hash verified. This does not test the actual game update and does not locate V6's fault. The current installer requires an already Android-loaded module and fails closed if unavailable; it no longer calls `Module.load`. A safe Android loading path and isolated render-hook test remain required. Do not install this optional game candidate as a working restoration.

Build the separate self-test using Python:

```
python client/native_party_tick/build_test.py --sdk <Android-SDK> --out <scratch-directory>
```

Requires NDK 26.3.11579264, build tools 35.0.1, platform 35 and Java 17. It compiles with warnings treated as errors, signs only an isolated test app, and never installs it. Package `com.saomd.nativeticktest` has no network permission, game library, accounts or game assets. A successful device run must log `SELFTEST_RESULT=0` and `PASS-native-frame-ABI-and-lifecycle`. Compilation or installation alone does not establish a pass.

On 2026-10-17 the isolated test passed on 5595, including the one-time connection callback. It checks argument forwarding, delta bounds, explicit activation, one-time enable/connect, suppression of duplicate updates, retirement and subsequent reactivation. It cannot prove that calling the real game update is safe, that Frida's render replacement works under Houdini, or that original co-op rooms/battles work.

There are no database calls, authentication changes, reward grants, Scout operations or Photon packet implementations in this component.
