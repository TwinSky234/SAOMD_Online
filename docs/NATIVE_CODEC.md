# Native JSON conversion for build 555

`client/native_codec.js` supplies the native value conversion needed to feed
personal-server responses into the original Scout parsers. It is opt-in through
`Connect-BridgeProbe.ps1 -NativeCodecTest` or `capture_client --native-codec-test`.
The observation probe verifies the complete executable-section hash before any
codec native calls. Failure stops hook setup and reports `native-codec-test` with
`accepted: false`.

This is a codec test, not a banner injection or working draw. It never invokes
Scout handlers, UI setters, transport, wallet or inventory methods. The emulator
must still verify the native ABI; passing Node tests does not establish that.

## Static ABI evidence

| Address | Observed behavior |
| --- | --- |
| `0xfc0300` | JSON parse: x0 libc++ string, x1 optional success byte pointer, x8 destination Value |
| `0xfc03a8` | On malformed JSON constructs an empty Value at the destination |
| `0xfc03fc` | On success copies the converted Value into the destination |
| `0xfc0584..0xfc05f4` | Existing caller demonstrates a 16-byte Value, map tag 11 at +8, and destruction after parsing |
| `0x18103b0` | Value destructor used by the native caller |
| `0xfcff30` / `0xfcff70` | Map signed/unsigned integer lookup with explicit default |
| `0xfd0194` | Map boolean lookup |
| `0xfd020c` / `0xfd01d4` | Nested map / Value vector lookup |
| `0x13385f8..0x133860c` | Scout parser reads vector begin/end and divides byte extent by 16 |

The generated ARM64 wrapper moves its third argument into x8 and tail-calls the
native parser. This avoids incorrectly treating a non-trivial C++ return as a C
struct returned in x0/x1. It uses a new executable allocation; it does not rewrite
the game's parser. The wrapper allocation remains reachable through the codec.

Temporary input strings are borrowed, never handed to native delete. Parsed
Values are destroyed in a finally block after synchronous use. Nested map/vector
pointers are borrowed only during that callback and must not escape it. Asynchronous
callbacks are unsupported. JSON is bounded to 256 KiB and Unicode is escaped into
ASCII, preserving surrogate pairs. Callers must also validate the Scout contract
before using decoded values; JSON conversion alone is not schema validation.

## Emulator check

Run the updated connector with the existing installed diagnostic APK and token:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\Connect-BridgeProbe.ps1 `
  -Serial '127.0.0.1:5575' `
  -Adb 'C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe' `
  -TokenFile 'C:\SAOMD-Bridge-Build\bridge\gadget-token.txt' `
  -Output 'native-codec-capture.jsonl' -Seconds 20 -NativeCodecTest
```

The test uses a temporary nested fixture to check unsigned IDs above INT32_MAX,
signed integers, booleans, missing-key defaults, empty/nonempty arrays and malformed
JSON rejection. Fixture values are not player values. Expected output is
`native-codec-test` with `accepted: true`, followed by `probe-ready`. Remain on Town;
Scout is still locked. No APK rebuild is needed for this host-script update.

Local validation: JavaScript syntax, Python compilation, and five probe tests,
including no native-codec calls on a rejected fingerprint and no hooks after codec
failure. Device execution remains pending until the new capture is received.

## First emulator result and revision 2

The supplied codec-test-20260924-225118.jsonl passed text verification but
reported `expected an integer`. It did not identify a stage, so this does not
prove which native call failed. Revision 2 fixes a boolean fallback passed as a
JavaScript boolean instead of numeric 0/1, and labels each fixture check. A local
regression test exercises the numeric argument boundary. Device verification is
still required.
