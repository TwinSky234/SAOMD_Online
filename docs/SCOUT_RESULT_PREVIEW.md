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
that later UI animation code has no side effects. Device screenshots now confirm the animation and result screen open. The
animation displays still placeholders and the result illustration is missing.
Presentation enum values and full result handling are not yet validated.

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
code compiles. The result event opens on BlueStacks, but artwork rendering is unresolved.


## Artwork diagnostics v2

The character master 36011 is six-star [Hero Rises] Kirito. The fixture's
animation_rarity=4 is still an experimental animation value; it has not been
changed just by equating it with master rarity. The screenshot's New!! and Lv1
also differ from the fixture fields and are not proof of an inventory update.

All three APK manifests were searched. Pack 2 lists the character_36011.png
illustration and its _1 through _4 variants. No images/lottery/still/ entries
were found in these manifests. That is evidence about the supplied packs, not
proof about the emulator's writable asset cache.

Native 0x1166798 formats images/lottery/still/{category}, clamps category to
1..3, resolves it through FileUtils, then calls 0xfc8d38 to enumerate the folder.
That helper uses native directory enumeration and returns false if opening the
folder fails. Empty enumeration yields an empty vector. This is a likely source
of unreplaced still layers, pending device capture.

Native 0xfbacf4 constructs the character illustration path, including a selected
variant and any master illustration override. It checks FileUtils existence and
falls back to images/character/no_image.png if missing. The read-only v2 trace
records that returned path and still-selection counts during the one fixture.
It also checks the base Kirito image, variant 4 and no_image through the same
FileUtils virtual method (+0xe8). No path replacement or asset injection is made.
Logs are capped at 80 events, exclude arbitrary filesystem paths and pointers,
and hooks are detached on disposal. The existing build fingerprint gate applies.

Use the same -ScoutResultPreview command with the v2 bundle. After opening Scout
and pressing single Scout once, provide the resulting JSONL. The screenshots
alone cannot determine whether the character path failed, a variant is missing,
or a later renderer did not attach the texture. No APK reinstall is needed.


## Artwork fallback v3 (pending device validation)

The uploaded SAOMD-Art-Check-20260925-112239.zip establishes that
character_36011.png is a 758-byte 128x128 RGBA PNG with every channel, including
alpha, zero. It is a transparent placeholder. character_36011_4.png is a
576622-byte CCZp container, not a directly readable PNG. Its decoded appearance
has not been verified locally.

The v2 device capture confirms FileUtils finds both paths and the UI selects
variant zero. The still selector requests seven category-three images and
returns an empty vector. The immediate fixture check reports identities, levels
and wallet unchanged (not a guarantee about every save field or delayed code).

scout_art_fix.js is included only in the explicit -ScoutResultPreview mode.
After the fixed fixture starts, it redirects master 36011 variant zero to variant
four only for the three inspected Scout callers (returns 1165978, 11659a8,
114d340), and only when FileUtils reports the variant exists. It does not update
the saved illustration selection or master records.

For an empty native still vector, it supplies up to the requested count (1..32)
from seven chapter-1001 story-image paths, filtered by FileUtils existence. These
are substitutes, not recovered original Scout images; the log explicitly says
source=bundled-story-images and originalScoutArtwork=false. Nonempty vectors are
preserved. Native copy-append helper c39804 allocates C++ owned strings and vector
storage; the original caller retains normal ownership and destruction. Each
borrowed temporary string remains live through the synchronous copy call.

Five focused Node checks pass for the fallback and result fixture, including
caller/master gating, empty-vector handling, unavailable assets, request limits
and unchanged fixture event construction. Native rendering, CCZp decoding and
story-image appearance still require BlueStacks confirmation. No APK rebuild or
backend draw is involved. The existing v2 diagnostic events remain enabled.
