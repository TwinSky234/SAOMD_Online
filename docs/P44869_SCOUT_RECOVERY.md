# Scout recovery checkpoint — V18c, 17 October 2026

Installed and checked only on BlueStacks 127.0.0.1:5595. Existing app data retained. No new draw, purchase, reward grant, API deployment or database migration was performed.

## Result

At 19:43:55 the existing pending draw passed the Java authenticated native readback acknowledgement (`scout-r5-jni-recovery-acknowledged`, then `scout-r5-confirmed-callback-recovery-complete`). On reopening Scout at 19:44:38 the refreshed preview reported `scout-r5-direct-jni-preview-draw-ready` and `scout-r520-live-list-count-4`. The visible wallet stayed 1000. This validates recovery of the existing journal and menu readiness; no new paid draw or recovered result animation was tested. The animation dispatcher declined the old presentation after acknowledgement.

## Causes and changes

- A pending journal previously failed the whole menu load, leaving the default banner. Retain the full authenticated catalog in read-only mode while recovery is pending; keep all new draws blocked.
- Diagnostic co-op hooks overlapped the protected level getter checked by the owned-character hydrator. The production candidate omits room diagnostics and preserves the native ownership pins. A regression check compares production hooks against that pin set.
- The installed baseline still rejected duplicate-only recovery with an empty new-character list. The source already supported it. The builder now patches only the fingerprinted installed recovery function and verifies exact agreement with that source. Existing native owners are verified without appending duplicate characters.
- Recovery uses an already observed original GameApi header and refreshes the read-only catalog cache after a validated acknowledgement. The initial delayed acknowledgement was rejected; a fresh authenticated proof succeeded. The 120-second proof lifetime remains unchanged.

## Build and validation

Candidate signed split SHA-256: `23220a75f1f1b9de5766c31de63945152f13f99a4ad01387ab123e68bcb78a79`.

Source native precursor SHA-256: `25e0ff26304baab108e9692fb8289224fb6c20de9394638edea7960c1237a871`.

66 targeted Node checks passed across Scout transport, gateway contract, delivery, native ownership model, duplicate recovery and co-op hook guards. Packaging verifies the game library fingerprint and byte equality of every unrelated non-signature payload against its pinned precursor. Android signature verification and partial split update succeeded. The baseline rollback split remains preserved.

## Remaining restoration scope

This candidate includes the earlier single-client co-op party-screen fix; it does not establish full multiplayer restoration. Two actual game clients, shared battle state, disconnect/rejoin and rewards still need validation. Town uses a distinct native TownNetwork; Town numbers and party discovery must follow its real room contract. Full original content downloads, all quest progression/drop rules, Guild/Friends and other original services remain incomplete. Existing banner image downloads are not the original full game downloader. No synthetic peers, invented reward tables or fabricated Town numbers were added.
