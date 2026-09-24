# Build 555 Scout footer lock

The supplied September 24 device capture accepted the executable-section fingerprint,
reported `probe-ready`, and selected `DummyDriver`. It did not reach a Scout list or
draw call. This verifies diagnostic startup on the user's ARM64-on-BlueStacks setup;
it does not verify any native draw integration.

Static analysis of the original ARM64 library now identifies a direct footer lock:

| Location | Behavior |
| --- | --- |
| `0x21faf18 + 13*8` | Relocated footer name `button_home_shop` (Scout entry) |
| `0x1174668..0x11746d0` | Finds `icon_lock_home_shop` and calls its visibility method with true |
| `0x11746d4..0x1174748` | Finds `button_home_shop`, casts it, and calls vtable slot `0x560` with false |
| `0x1176e44` | Touch callback obtains sender tag and dispatches it |
| `0xe7fe1c..0xe7fe28` | Remaps tag 13 to scene 23 |
| `0x21faf18 + 23*8` | Relocated name `button_character_lottery` |
| `0xe80f6c` | Scene 23 availability jump leads to `0xe80ed0` (inverse tutorial-state predicate) |
| `0x12c7790`, `0x12c7794`, `0x12c7798` | Dummy scout list, detail and draw handlers immediately return |

The footer lock block has no conditional offline check. Merely changing a server
function-lock field or the global offline predicate cannot supply working Scout.
The future adapter needs both a scoped footer unlock and implemented list/detail/draw
callbacks with inventory and wallet synchronization. No unlock is enabled by this
change. The scene-availability check and the footer lock are separate operations.

The observed offline checks at `0x117bb1c` and `0x117c9f0` belong to diamond display:
they select the offline value 1000. They are not the footer lock.

Reproduce the evidence with Capstone and pyelftools installed:

```powershell
python -m tools.trace_scout_menu "path\to\split_config.arm64_v8a.apk" --output scout-menu.json
```

The tool validates the original APK hash and resolves ELF relocations and load
segments. `native-scout-menu.json` records its output; it is static evidence, not a
runtime patch or proof of working Scout.

## Capture controls

The updated connector accepts `-Seconds` (10–1800, default 180) and `-StopFile`.
By default the stop path is the capture output path with `.stop` appended. From a
second PowerShell window, create that file to stop without Ctrl+C:

```powershell
New-Item -ItemType File -Path "C:\Users\chio1\Downloads\SAOMD-BlueStacks-Bridge-Test\client-capture-02.jsonl.stop"
```

This requires the updated host scripts; the previously downloaded helper does not
have this control. Existing stop files are rejected before connection. The stop
file remains after capture, and a new output name should be used for each run.
Capture stays usable when Scout is locked: remain on Town. No new capture is
required just to reproduce the static footer analysis above.
