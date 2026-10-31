# Test28 follow-up, 1 November 2026

Read-only USB diagnostics from installed build60930 are retained locally at
outputs/ios-test28-integration/latest-scout-status.json (outside the repository).

The Scout list reports phase `delivered`, one catalogue, zero missing artwork
and zero failures. The user confirms the Scout posters now display.
`account_menus.draw_hook_active` is false. Source inspection confirms that
ScoutDrawService has no caller in the installed account menu runtime. Therefore
this build supports catalogue browsing, not a completed draw integration.
Do not describe this as an account block or claim a pending draw was checked:
the diagnostic does not include the transaction journal.

The Town screenshot still lacks the promotional Scout banner/shortcut. The
current BannerWidget listener restores Shop/Mission only; it does not hydrate
the promotional banner catalogue. This is separate from TopLotteryUI artwork.

The quest-number correction uses the exact `tag` from each of
the 249 original main-story quest records (including `Quest 1-1`, `Quest 2-1`
and `Story 2-2`). It observes the original QuestSelectButton refresh2d8150 and
restores text_quest_number only after checking its class, quest and difficulty.
The original lookupedf0 and Text::setString9ba97c are used. No quest, account,
formation, objective or reward is mutated by this display correction.
Portable projection/label assertions pass on Windows. Apple compilation and
synthetic tests passed in run41235554511, from canonical source2ab8b7f:
https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41235554511

Character Scout draw activation is now connected in that candidate at the exact
original DummyDriver slot1dea54. The original GameApi result callback owns UI
delivery. The bridge checks the current registered owner, native roster, wallet,
formation and original pool masters before preparing a durable transaction.
The existing archive is hash-checked off the rendering thread before charge;
this is integrity verification, not the requested original selective downloader.
Pending transactions reuse their saved key. Failed preflight delivers one
original empty503 response so the UI can stop connecting. Ownership/mapping and
the native resume checkpoint are committed before the delivery acknowledgement.
Existing characters, skill state, equipment records and assignments are retained.
New character assignments must be empty. Synthetic tests cover request timeout,
native delivery interruption and checkpoint rejection/retry without extra grants.

The actual compiled bridge passed108 reader and108 trampoline cases for54 hooks.
Bridge SHA256: 7935b75521d8ac035e11ed18db1c7d9841bc9e94c9c19a8e2b29192a41d42e6c.
The thin Test29 candidate is15,684,573 bytes, build60931, same startup3 bundle.
IPA SHA256: 57cb57db92d1fefec3eeb5df9a6edbb81b8f05aee6681e37e2443e5960c20d38.
It has NOT been installed or verified on the phone. It does not include a Town
promotional banner restoration or working weapon Scout backend.

Weapon research now executes original consumer434230 with lottery type1,
original constructor6f8700, original equipment lookupca94 and both original
stat refresh calls6d9c28 against pinned equipment masters. A synthetic R2 Iron
Sword is appended to the equipment vector at188 with level1; the pre-existing
equipment and character bytes are unchanged and the original result event fires
once (event dispatch modeled). This establishes the original native path, not
physical delivery or original server odds. Tools: verify_ios_weapon_scout_consumer.py
with --ipa; verify_ios_scout_draw_failure.py verifies the original failure decoder.

Read-only backend inspection found equipment master records, but no owned-weapon
inventory table or configured weapon banner/pool. The existing banner_pool is
character-only. Only tips_equipment_lottery is archived, not a verified weapon
pool/odds response. Weapon draws remain unavailable under the user's instruction
to use verified original rules; no weapon pool/rate was invented or activated.

Remaining: native Town promotional catalogue/render/action integration; weapon
catalogue, backend ownership/transactions and native delivery/recovery; original
selective download callbacks; physical character-draw, restart and label checks.
The physical iPhone account was subsequently found to lack its character Scout
rollout entry (the three enabled rows belonged to other test accounts). Its
registered_scout_rollout entry is now enabled for1x/11x, using an identity-scoped
upsert and independent readback. Its diamond balance was verified unchanged.
This changes only the feature gate: no native save, formation, diamond or
inventory record was reset/edited and no draw was made. Installed Test28 still
lacks its native draw hook; backend activation alone does not complete delivery.

Town follow-up evidence (not integrated): original iOS fetchBanners is driver
slot105, DummyDriver1df8f8, RealDriver586df0. Its GameApi entry412580 constructs
the exact callback11bb828 and calls driver vtable348. Original parser5d0afc
reads `banners`; Banner decoder217c84 reads `id`, `position`, `closed_at` into
12-byte records (offsets0,4,8). The callback43829c copies the vector to API4b8
and emits the original change notification. saveBannerLog is slot106/1df97c.
The working Android implementation client/p4301_town_restore_hotfix.js injects
validated master IDs only into an empty original BannerWidget input vector,
routes images through its verified cache and keeps original rendering.
Current scheduled promo masters10 and15 match the iOS originals exactly:
images/lottery/002/20021_scout_banner.png -> source20023 and
images/lottery/003/20033_scout_banner.png -> source20033. Their small original
images exist in the public content-assets service, but are not in the current
Scout-art manifest (which contains Scout top posters). Rendering needs these
separate image pins/cache delivery, the native banner catalogue notification,
and original navigation/acknowledgement wiring; merely showing the parent node
would not restore the feature.

Test29 phone follow-up: the user confirms quest numbers returned. After an
initial generic purchase failure message and a long wait, refreshed USB status
reports one draw request, one delivery, zero draw/checkpoint failures and
`delivered-and-checkpointed`. The independent backend has one25-diamond receipt
for character12001 and a259->234 balance, not duplicate charges. The first draw
verified all41,905 cached resources (zero missing/bad hashes). Cold restart has
not yet been tested. Whole-archive preflight remains a latency issue; it is
reused only within the running process and is not the selective original
downloader. Aggregate evidence: ios-test29-scout-device-validation.json. No new
draw, grant, rollback, account reset or formation edit was performed for this
read-only check.
