# Original client coverage and current implementation gaps

23 October 2026. This is the current coverage record; older milestone labels
are historical. The target is the original online flow on the account-connected
build555 derivative, not replacement of that build with the ARMv7 build510 APK.

## Evidence reviewed

The supplied original APK is 772,584,084 bytes, SHA-256
`604fd7eef72410fe6d33d891571c19c93d3accb6e43e52645895948b03e743d8`.
The new reproducible [feature inventory](../analysis/saomd240/feature-surface-20261023.json)
reads its complete native bytes and ZIP directory, verifies APK/native hashes,
and records 407 bundled UI scenes and 186 path-string candidates across 32
semantic prefixes. Prefix filtering can omit unknown families. Path strings
are not verified request schemas or proof of complete behavioral analysis.

The existing local content audit checks size and MD5, not just names, against
the original English manifest and all three preserved asset packs. Of 44,385
records, 21,286 match declared bytes, 18,144 have different bytes and 4,955 are
missing from those archives. Different bytes may represent later versions;
they must not be advertised as exact 2.4.0 content. ZIP records can overlap
individual assets. These counts are not unique installed byte totals.

## Coverage

| Original feature / concrete evidence | Current implementation and required proof |
|---|---|
| Login, registration, naming: `user/register`, `user/@me`, tutorial routes | Authenticated account mapping exists. Original first-login naming and tutorial transaction flow are not restored end to end. Preserve existing accounts. |
| Town, room number, player profiles and movement | Mutual correct avatars and switching were user-verified on V42. Later lifecycle/render-thread failures prevent certifying the current candidates as generally stable. |
| Promotions/news: banner and announcement candidates, Town UI | Promotion work exists; verify current banner ordering, click destinations, read state and expiry against actual original callers. |
| Diamond shop and item exchanges: `user/diamond-shop/filter`, `item`, `guild/shop` | Native diamond shop and private free-pack credit were verified previously. All exchange/catalog transactions are not restored. Original payment service is not available. |
| Scout: 13 lottery request candidates, native list/result scenes | V74 cleared the old claimed receipt using native ownership proof; V75 menu readiness user-verified. A new paid draw and every historical draw mode are not newly validated. |
| Party formations, owned characters, equipment, assists, upgrades | Existing owned teams are retained; no default team should replace them. Peer leaders/backups and levels were verified on V67. Full equipment, assists and combat stat parity remain incomplete. |
| Quest search/join: 12 quest-board path candidates | Same room, admission, visible leader/backups and Ready propagation verified. Exact current lifecycle still needs integration validation. |
| Co-op start: `quest/multi/start`, native start/phase handlers | Only free event 4202021 uses a bounded local status acknowledgement. This is not persisted server run authorization or support for every quest. Native party maximum remains three. |
| Shared battle: native Photon battle handlers | Guest entered a quest; host actor replacement remains broken. Both clients must share movement, enemies, damage, character switching and completion before calling co-op restored. |
| Give Up, completion and return: `quest/multi/save`, `quest/result`, `quest/result-party` | V77 host entry and guest Give Up crashed. V78 covers the separate Town initializer with exact captured-formation recovery. Runtime proof is pending. |
| Quest drops, clear rewards and progression: `quest/reward`, `quest/treasure-reward`, user quest routes | Authoritative run validation, atomic reward application, retry protection, consistent peer results and native reconciliation are not implemented/verified for co-op. Do not grant guessed rewards. |
| Story/events, difficulty, access keys | One native free-event difficulty mismatch corrected. Every event's selection, prerequisite, entry cost and progression still require its own contract validation. |
| Gifts, missions, login rewards and campaigns | Original request/UI evidence exists; complete server eligibility, claim and persistence flows are not restored. |
| Friends, followers, guilds and guild shops | Original candidates and UI exist; this does not establish compatible private services. |
| Ranking/PvP boards and event rewards | Repository backend capabilities do not prove original native screen or reward integration. |
| Content update/download dialog, byte size and progress | Original manifest and UI exist; original callback/activation wiring is not verified. Available bytes need a compatible private manifest and verified activation/rollback. Never fake a successful download for missing content. |
| Account transfer, restart and disconnect/rejoin | Need multi-device/session and native-save reconciliation tests. No account resets or inventory clearing are part of this work. |

## Required implementation order

Resolve the host's actual actor replacement and the guest's return path first.
Then validate one full shared quest and implement persisted start/save/result
transactions from verified parser contracts. Broaden quests only after entry
rules and rewards are established. Other services and the original content
downloader require the same client-parser/backend/content verification.

The original APK contains client code, not the discontinued server source or
all downloaded assets. No single unlock or database table can restore every
feature. This inventory is an evidence checklist, not a claim that the entire
native engine has been reverse engineered.
