# Experimental native party frame bridge

This is a staged development experiment for the fingerprinted P4.48.69 ARM64 build. It is **not a multiplayer restoration or a release**.

Both original 2.4.0 ARMv7 and offline ARM64 images retain the PartyNetwork update at virtual slot 31. The original is Thumb 0x698099; P4.48.69 is 0xc9d434. The failed V7 game test did not observe that update or Photon service. V6 manually called complex game updates through Frida and reached Photon lobby, but subsequently faulted in BlueStacks libhoudini. The exact fault cause remains unknown.

This component tests whether a direct compiled ARM64 call can provide the missing update without the JavaScript-to-native call used in V6. That hypothesis has not been validated with the game. It does not locate or restore the original scheduler.

The intended wrapper forwards the original render arguments, derives a bounded monotonic delta, enables and connects once, and calls the supplied original update only after an explicitly requested Party owner passes its vtable check. An observer suppresses the bridge's extra update when the original frame already updated that owner. Destruction must retire the owner. The wrapper assumes render, update observation and destruction are serialized by the game GL thread; this is a required integration check, not a proven lifetime guarantee. No game address is embedded in the C component.

V8 attempted `Module.load` before replacing render, and the game crashed during startup inside libhoudini, before `st_configure` logged. The game was immediately rolled back and its original split hash verified. This did not test the actual game update and did not locate V6's fault.

The new `tools/build_p44869_jni_frame.py` implements the proposed Android loading path using an ELF dependency on the existing Gadget library. LIEF 0.17.0 adds `libsaomd_party_tick.so` to DT_NEEDED. The builder verifies every original executable section's bytes and virtual address, plus exported symbol addresses. It pins the complete baseline split, preserves game library and DEX, and rejects unexpected native imports or constructors. All work is on copies. A bridge can also be exercised through the separate SDK probe with the paired `--gadget` and `--bridge` arguments and `load_probe.js`; this performs no Photon operations.

The installer no longer uses Module.load, Interceptor.replaceFast, or any inline hook on nativeRender. Instead it attaches to the cold nativeInit entrypoint, obtains that invocation's valid JNIEnv, and calls the C helper to RegisterNatives for Cocos2dxRenderer.nativeRender()V. The wrapper calls the unmodified original render function directly. JNIEnv is never cached. Other development adapter instrumentation still uses inline hooks, so this is not a claim that all Houdini/instrumentation risks are removed.

Stages are `--mode load` (original boot unchanged, bridge merely loaded), `--mode pass` (pure JNI render forwarding), and `--mode party` (explicit co-op request activates guarded update). The older private-Photon builder's `--native-tick` option alone does not provide the ELF dependency and is insufficient. Do not present an experimental candidate as a working restoration.

Build the separate self-test using Python:

```
python client/native_party_tick/build_test.py --sdk <Android-SDK> --out <scratch-directory>
```

Requires NDK 26.3.11579264, build tools 35.0.1, platform 35 and Java 17. It compiles with warnings treated as errors, signs only an isolated test app, and never installs it. Package `com.saomd.nativeticktest` has no network permission, game library, accounts or game assets. A successful device run must log `SELFTEST_RESULT=0` and `PASS-native-frame-ABI-and-lifecycle`. Compilation or installation alone does not establish a pass.

On 2026-10-17 the isolated test passed on 5595, including the one-time connection callback. It checks argument forwarding, delta bounds, explicit activation, one-time enable/connect, suppression of duplicate updates, retirement and subsequent reactivation. It cannot prove that calling the real game update is safe, that Frida's render replacement works under Houdini, or that original co-op rooms/battles work.

The separate JNI mode (`am start ... --ez jni true` in a fresh test process) rebinds a synthetic nativeRender on a render thread and checks 600 forwarded JNI invocations. It passed on 5595. Android dependency loading passed in the isolated Gadget probe. The real load-only game reached its title screen, and the pass-through game logged frame 300 and entered Town normally with user confirmation. These observations establish those stages for that run; they do not prove the exact causes of V6/V8 or validate multiplayer. Party-stage results belong in the task's external evidence report.

There are no database calls, authentication changes, reward grants, Scout operations or Photon packet implementations in this component.

The later opt-in `--room-diagnostics` records separate actor/error arguments, mapped/readable property-table metadata and scalar counts, original RoomOptions, and callback-scoped phase markers. It reads no arbitrary room/player property values or keys. The native catalog decoder is bounded to 64 conditions and reports only type-15 item requirements; item/amount observations are restricted to the exact callback callsites. No condition is bypassed.

Runtime tests established errorCode=0 and 12 readable room-property entries. Quest 4750001's runtime requirement was one item 50005; the native item record was absent, and the callback returned normally before disconnecting. Other tested quests passed the entry branch and faulted during the accepted-state event. These are separate paths, not proof of a single missing Photon property. The original game split was restored and verified after diagnostics. See the task's SAOMD-room-callback-findings.md for exact run evidence. `python -m tools.p44869_coop_entry_contract` independently reads the pinned public reference catalog without accessing an account.
