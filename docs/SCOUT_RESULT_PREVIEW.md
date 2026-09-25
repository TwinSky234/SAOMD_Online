# Local Scout result-screen preview

This opt-in test sends one local result-display event, not a backend draw. It
requires `-ScoutResultPreview` (which also enables the verified Scout preview).
The single Scout button sends a fixed fixture: existing owned character 1,
master 36011, captured level, is_new=false, animation_rarity=4. It permits one
fixture per app launch; eleven draws and other request profiles are rejected.
The rarity/item-type fixture values are experimental presentation values, not a
verified production metadata policy or a random draw.

`scout_result_preview.js` constructs a zeroed 0x80-byte result envelope containing
the tested native record vector. It fills remaining-resource +0x20, banner ID
+0x28 and count type +0x2c. It calls `0xdd8f04` with the resolved event name
`GameApiEvent::drawLotteryEventName`, success=1, deferred=0, empty message and
status=0. This mirrors the immediate event branch in `0xe25454`–`0xe2546c`.
Native result records are released after the immediate event returns, as the
original parser releases its temporary records after completion callbacks.

It does not call `0xe249ec`, character hydration, wallet setters, or the backend.
It compares IDs, levels and the client diamond balance immediately before and
after event delivery. This comparison does not cover every save field or prove
that later UI animation code has no side effects. Animation/rendering, the
presentation enum values and result-screen handling remain device-test unknowns.

Expected events: `scout-preview-result-fixture-start` then
`scout-preview-result-fixture-return` with
`identitiesLevelsAndWalletUnchanged: true`. A returned event alone does not prove
visible success; include a screenshot or describe what appeared. The wrapper
stops the test app at capture end. No APK reinstall is needed.

The full character hydrator was inspected further: it reads experience, limit
breaks, abilities, active/passive/slot skills and equipment. Scalar defaults do
not establish preservation of every collection; the slot-skill updater is called
even when its array is absent. Backend inventory completion therefore remains
separate unfinished work. This preview deliberately tests presentation first.

Local checks: 22 Node tests pass, including single-use gating, rejecting unknown
requests, envelope fields, synchronous event lifetime and cleanup. Python capture
code compiles. The real result event still requires BlueStacks validation.
