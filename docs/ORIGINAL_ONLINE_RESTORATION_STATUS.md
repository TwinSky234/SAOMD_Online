# Original online restoration â€” quest co-op integration remains experimental

**24 October startup update:** 26,042 main resources recovered; 1,102 main / 17 preload remain missing. The 13 declared username/download UI dependencies pass original-URL full/resume delivery checks. A persisted new-install observer is compiled and staged against the installed identity implementation. Gameplay activation is disabled; the separate Android probe is unconfirmed after emulator disconnects. Existing SAOMD installations, account and formation remain unchanged. [Evidence and remaining integration](ORIGINAL_STARTUP_INTEGRATION_V101.md).

**Original first-login audit (23 October):** Original name-entry factory, download UI and tutorial API surface are mapped. Hash checks verified 17,241 full-manifest payloads; 27,144 are absent, including tutorial/reward masters. Audit tooling and [evidence](ORIGINAL_FIRST_LOGIN_AND_DOWNLOAD_AUDIT.md) are saved separately. No new APK or account changes were made.

**Latest (23 October): V95 Java bases/V97 ARM splits are installed on both clients. Native item construction/readback passed per account (2003 ×25 on 5595, ×4 on 5555; five keys at zero), and a V96 completed co-op produced matching results on both clients. Formation 2 remains selected on 5595. Reward fields are still zero; their original decoder offsets are now verified. Only verified original rules are allowed, so new reward/key/progression writes remain disabled. A targeted analytics guard is installed; GLThread/Houdini crashes remain unresolved. See [current evidence and limits](QUEST_RESULT_AND_STABILITY_V97.md).**

**Historical checkpoint: V64 restores the missing native host Party record through
the original parser. Live model/status readback passed; both clients are updated.
Two-client admission and avatars remain under test. Recreated-render-thread
crashes remain unresolved. Read [CURRENT_HANDOFF.md](CURRENT_HANDOFF.md) and
[V64 evidence](QUEST_COOP_HOST_RECORD_V64.md). V62 remains rejected.**

The following entries are historical implementation checkpoints:

V62 update: V61 verified both actors were connected but both published game ID
1, despite different authenticated mappings. The adapter also passed Party
Number as slot preference. V62 translates only co-op identity property/roster/slot
boundaries and uses the original automatic slot assignment. Both clients have
V62 and passed startup; 38 targeted checks pass. Live peer rendering and battle
remain unverified. See [V62 evidence](QUEST_COOP_IDENTITY_CORRECTION_V62.md).

V60's same-room join remains verified (actor 2/error 0), but matching numbers do
not establish a complete co-op roster. V61 diagnosed the duplicate IDs rather
than a missing game-state transition. See [V60/V61 evidence](QUEST_COOP_ROLE_CORRECTION_V60.md).

The following V59/V58 entries describe earlier checkpoints:

V59 update: the user confirmed live search-list display, but V58 created a new
room when joining. 5555 now has the guarded metadata/handoff correction; 5595
retains its V58 host room. Real same-room joining remains pending verification.
See [V59 evidence and correction](QUEST_COOP_JOIN_HANDOFF_V59.md).

V58 update: both clients now have the isolated quest directory candidate. The
authenticated app-to-directory search passed; native party-list/join and battle
tests remain pending. See [V58 scope and evidence](QUEST_COOP_DIRECTORY_V58.md).

19 October update: the user confirmed the account balance updated to 100 after
the free Shop test. The isolated `saomd-shop` v1 is deployed; `saomd-api` v29 is
preserved. 5595 now has V57 quest-entry diagnostics over V56 ARM payload, with
the existing V55 base and app data preserved. 5555 stays V42. Quest search and
join currently reach empty offline driver handlers. No quest joining or battle
success is claimed. See [current checkpoint](FREE_SHOP_AND_QUEST_JOIN_STATUS.md).

The following is the earlier promotion/Shop rollback checkpoint:

18 October 2026, Singapore time. Branch `restore/p44869-original-multiplayer`.
The user confirmed both V42 clients show the correct peer avatars, remain open,
and can change Town numbers. This replaces the earlier V41 retry-dependent result.
5555 retains V42. 5595 now has the V48 promotion-cache base and V49 promotion-only
split (V51 Shop hook removed after reported Scout regression). App data is preserved. See TOWN_PROMOTIONS_AND_SHOP_V51.md for
precise scope, failed experiments and validation. The user confirmed Scout opens
again after the V51 rollback.

The earlier V37 successful sample was followed by a new-GL-thread crash on 5555.
V39/V40 reconnect crashes also remain unresolved; none establishes that the
wrong character caused the connection-stage crash. No all-crashes-fixed or
full-original-restoration claim is made. See TOWN_PEER_CHARACTER_RESTORATION.md
for exact code, validation, installation and remaining limitations.

The original 2.4.0 APK is a verified reference. The tested client remains the
database-connected build555 offline derivative, version 3.0.2. These are not
interchangeable builds. The user's two images are the visual reference for the
stock Town controls and downloader; they do not specify the missing server rules.

## Installed and observed on 5595

V21 signed ARM64 split SHA-256:
`6f89e79738ae444732447d23d8be9304d6665be9adf546a020bb8dcca4fa19f8`.
Updated with app data preserved. Original P4.48.69 rollback split is retained.
The user subsequently authorized installing the same ARM64 candidate on 5555. Its original base and ARM64 split were preserved, certificates and Java Scout API compatibility checked, and app data retained. No database/API deployment, reward
grant, purchase or new Scout draw was made during this checkpoint.

Town now connects through its original native scheduler, joins or creates a real
private Photon room, and displays its native Town Number. V19 showed 64807, then
the original empty-destination Move control switched to 64771. Town History
displayed the prior room as ONLINE. Native callbacks returned normally. This
establishes single-client Town creation, switching and history for those runs;
it does not establish remote avatar/movement/chat synchronization.

V21 formed the free quest 4202021 co-op room with visible Party Number **28696**.
The user confirmed the number. The screenshot and logs agree; createRoomReturn
reported actor 1/error 0 and returned, followed by SDK state 15. Depart was not
pressed and no battle reward was granted.

Scout recovery from V18c is retained. Its earlier verified journal acknowledgement
and fresh four-banner readiness are documented in P44869_SCOUT_RECOVERY.md. No
new paid draw has been tested in V21.

## Two-client failure investigation

V22 was installed on both authorized instances. Both entered Town, initially
48934 on 5555 and 69250 on 5595. Moving 5555 explicitly to 69250 crashed at
00:24:23.713, SDK state 2, on a newly created GL thread. It did not establish
a successful shared-room join. V22 compiled region selection and its isolated
self-test passed, but did not fix this real game reconnect crash.

V23 detached the cold nativeInit hook after the first initialization and logged
render-environment transitions. It started and displayed saved Town 69250, but
an automatic Move at 00:31:23 reached SDK state 15 then terminated with a native
stack-protector report at 00:31:33.017. This is not a stable multiplayer release.

V24 added native handler markers, but attaching to the stack-failure PLT entry
was unsupported by Frida. The adapter disabled itself. That user test is not
evidence of a working reconnect. V25 replaces that unsupported attachment with
a compiled failure observer at the verified __stack_chk_fail import slot
0x247ff70. It logs the caller, forwards the original terminating check, and
restores import-page permissions after installation. It does not suppress stack
protection. V25 is installed and currently under test on both 5555 and 5595. Its signed split SHA-256 is 16d83348e8df7169d48af5e49733e04758ca39e483142a2cdf81f5e6fed6213a. The former V22 process on 5595 had crashed at 00:31:23.208 (fault address 0x10), just before the second client logged its Town departure. V25 on 5555 created Town 08161 at 00:40:00 and successfully moved to 69250 at 00:42:02 with actor 1/error 0; both handlers returned. This does not establish a second actor, because 5595 was no longer connected.

The visible same saved Town Number alone does not prove that Photon accepted
both actors or that remote profiles/avatars were exchanged. Missing avatars,
movement, chat and two-player battles remain unverified.

At 00:46:23.711 V25 on 5595 joined the shared Town as actor 2/error 0, and
its native handler returned. Both real clients were accepted into one room.
They still did not show each other. 5555 then crashed at 00:46:49.363 and 5595
at 00:46:57.558, both with null dereferences at address 0x10. 5595 briefly
rejoined as actor 3 after the host disappeared. The absence of a stack-check
observer message means these null dereferences were not stack-protector failures.
The anonymous translated x86 PCs are not native ARM RVAs.

V26 signed split SHA-256:
7a1a21248334e3a5c53afa843b5dca51024ba06397a5ff1d13e302cf7104ca47.
It is installed on both devices with data retained and passed startup/300 frames.
It adds bounded roster counts (including duplicate/zero UID counts, no raw IDs),
and a fatal-context observer that always returns false to propagate the original
exception. V26 then measured two distinct Photon actors but duplicate game UIDs on both clients. 5555 failed at 00:55:44.575 and 5595 at 00:55:54.921. Both initial fatal contexts gave ARM PC 0x178af00 and LR 0x17add18. Static disassembly shows a null manager receiver at a lookup routine called from Cocos node destruction. The later stack-protector reports follow these first access violations and should not be mistaken for the first fault. V27 adds a bounded saved-frame trace to identify the caller responsible for the node lifecycle. It is installed on both devices; signed split SHA-256 13b2fa2f004173397a7fb18d5fa239d7ff97aeb6a2cf0bf7d62eaaf370067365. The V27 test reproduced both failures. Its first saved frames were 0xee3b74, 0xee0060, 0x180cfc4, 0x17f4bb0 and 0x17f77e8. Native RTTI identifies 0xee002c as Field::update and 0xee3b30 as FieldHorizontal method slot 198. The failure follows its controller virtual call at 0xee3b70 into Node destruction. Native RTTI independently confirms the caller at 0x17add14 lies inside cocos2d::Node destruction: its vtable 0x221dd78 has destructor slot 0 at 0x17adc88.

Static native evidence: c8b0ac reconstructs the roster from each Photon player,
using custom property uid as a 64-bit integer, or std::stoull on the Photon
player name as fallback. This is a concrete identity contract; duplicate IDs
are now directly measured in the reconstructed native roster. Both native offline
saves display UserID 1. Correcting the identity contract still requires keeping
owned-character checks and remote-profile lookup consistent; blindly rewriting
only the global native ID would be unsafe for existing progress.

## V28b guarded-field candidate

Signed split SHA-256: d19e2d9cbb01128bb58a9e54912467b7918460e27c0f28c6fdddc4ab58ac249f.
Installed on both authorized instances with app data retained; both passed 300
startup frames. The user reported both stayed open, but logs showed different
Towns: 89106 on 5555 and 47989 on 5595. This did not test shared-Town stability.
Moving 5555 explicitly to 47989 at 01:18:34 returned actor 2/error 0; both
rosters then contained two actors and one duplicate native UID. 5555 failed at
01:19:36.831, after about 62 seconds. The narrow guard did not fire.

The new observer runs before original Field::update. Mutation is allowed only
while a tracked, correctly typed Town owner is in native state 5, the Field
vtable is the pinned FieldHorizontal vtable 0x22cae90, its controller and virtual
slot are readable, and controller slot 0x520 equals Node destructor 0x17adc88.
It clears only Field+0x360, whose existing original update handles null, avoiding
that exact destructor-as-getter dispatch. It does not alter valid or unknown
controller getters, call a destructor, suppress exceptions, modify native user
IDs, or write account/progress data. A bounded one-per-controller-change marker
records actual vtable/getter RVAs to validate this hypothesis on Android.
Tests verify the observed-invalid case, valid-getter preservation, inactive Town
isolation, unexpected Field type preservation and Scout opcode-pin isolation.
Native Field type/getter behavior still needs device validation.

## V29 destructor-thunk correction

V28b's final controller marker at 01:19:36.632 identified FieldHorizontal
vtable 0x22cae90, controller Node vtable 0x221dd78 and getter 0x17b2958.
Static disassembly confirms that getter is a single branch to Node destructor
0x17adc88, not the direct destructor address V28b checked. Normal PlayerObject
vtable 0x22e0ac0 uses getter 0xf5a530, which reads self+0x300 and returns.
The first fatal context remained PC 0x178af00/LR 0x17add18, with Field caller
0xee3b74. This isolates the missed dispatch; it does not establish why the
controller lifetime ended or prove duplicate IDs caused that disposal.

V29 pins the thunk bytes ccecff17f44fbea9fd7b01a9 and additionally rejects only
the observed Node-vtable/thunk pair under the existing active-Town/Field checks.
The original Field::update branch at 0xee0048 handles its null weak controller.
Tests cover direct and thunk destructor dispatch, valid getter preservation,
unknown controller isolation, inactive Town and other Field types. Fatal
exceptions and original stack protection remain enabled.

Signed split SHA-256:
878542551b21af6e2cd5936dcbd0656296b1f9e57d5c868afa22b07364ec72af.
Installed on both authorized instances with app data retained; both passed
300 startup frames. Shared-Town testing is pending manual title navigation.
The original game library and DEX files remain unchanged, signatures v1/v2/v3
verified, and the previous Scout recovery is retained. No backend deployment,
native-ID rewrite, draw, purchase or account reset was performed.

A read-only schema query confirmed players has UUID id, display_name and
player_code, but no native_user_id/native_player_id or name-confirmation marker
in players/player_profile. A consistent account-backed native ID mapping remains
needed; no schema or account rows were modified.

## First-login name flow

The original InputNameUI RTTI exists in both binaries: reference ARMv7 vtable
0x14ec548 and current ARM64 vtable 0x23e7d70. The current constructor is
0x13bd7bc, initializer 0x13bd8d4, and length check 0x13be7b0. The native UI sets
a 10-character maximum and branches through the offline predicate when its
button is accepted. The current Android identity bridge independently enrolls
an account before Link Start, while the bootstrap server defaults display_name
to Adventurer. Neither proves that the stock native name was synchronized.
The requested original first-login flow and account-bound name saving are not
implemented yet. Existing accounts must not be reset to trigger onboarding.

## Implementation evidence

TownNetwork has vtable 0x2278c58, constructor 0xca2568 and scheduler setup
0xca3e54. Its virtual update slot 31 is the base update 0xc8aed4, unlike the Party
override 0xc9d434. The adapter tracks construction kind, verifies the owner type,
and opens the offline predicate only inside that tracked owner's connect wrapper
at return address 0xc8a334. It does not globally enable the online driver.

Town uses Photon application version `saomd-p44869-private-town-dev-v1`, separate
from Party's existing development namespace. Region selection remains Asia.
The original scheduler services Town; the Party C frame bridge is not requested
for Town owners. Destruction retires the tracked owner. Original native game code
and DEX are preserved. This remains anonymous development networking, not
authenticated account-bound multiplayer.

Party creation at 0xc990f0 generates a native five-digit room name only when mode
+0x322 is 1. The missing-name recovery is limited to an already-entered native
CREATE operation, state 3, a nonzero quest, empty inline name and the exact Party
owner. It selects the existing generator; Photon still accepts or rejects the
real room. It does not create a second room or convert a join operation.

The visible Party Number comes from **PartyNetwork+0x340**, while the Photon room
name is **+0x2a0**. The original UI reads +0x340 at 0x1273a80 and serializes it into
room properties during creation. V20b proved generation alone leaves that field
empty. V21 mirrors the generated number before property serialization at
0xc9918c. It accepts only a terminated five-ASCII-digit inline C++ string, fills
an absent public number, and on retry replaces only its own previous value.
Existing initialized public numbers are preserved. This private number mapping
does not reproduce the original HTTP party registry.

All new function/callsite prefixes are pinned against the exact native image.
Tests cover owner/type isolation, thread/callsite gating, original Town scheduling,
native creation fallback, initialized-name preservation, bounded string parsing
and number publishing/retry. Production hooks are checked against Scout's native
ownership opcode pins. The earlier diagnostic-pin collision is not reintroduced.

## Remaining feature matrix

| Feature | Current evidence / remaining work |
|---|---|
| Original first-login name prompt | Native UI and submission branch identified; account-backed integration remains unimplemented. |
| Scout banner menu and pending recovery | Four banners and existing receipt recovery verified; V21 retains fix. New draws/result presentation not retested. |
| Town Number / Move / History | V42 user-confirmed shared Town and switching; retain earlier failures as historical evidence below. |
| Remote Town players, movement and chat | Correct mutual avatars and Town switching confirmed on V42; chat and exhaustive reconnect/soak testing remain unverified. |
| Co-op creation and Party Number | Native party screen and number observed on V21. |
| Find Party / Search Number / friends-only slots | Original HTTP registry/join bridge remains incomplete. Visible number alone does not prove another client can join. |
| Co-op battles, scene transitions, reconnect/master change | Not validated with two actual clients. |
| Database ownership / formation in multiplayer | Persistent authenticated account-to-numeric-ID mapping is deployed and verified on both apps. V42 maps wire identities and hydrates selected peer characters. Photon remains development-only; complete co-op formation/authentication integration remains incomplete. |
| Story progression | Existing restricted main-story service; not evidence of all event/co-op progression. |
| Drops, rewards, missions, event points | Original catalogs exist; complete server-authoritative run validation, item consumption and idempotent reward delivery remain incomplete. |
| Town promotion banner / Shop | V48 displays three original Scout promotions and opens Scout; selected advertised target still unverified. V51 Shop attempt rejected after user-reported Scout regression; 5595 restored to V49. Exchange and payment services incomplete. |
| Guild / Friends / mail / upgrade services | Not restored by the room adapter. |
| Full original downloader | No published full-content release/files; only banner PNG sync exists. Stock download confirmation/progress remains unconnected. |

## Content audit and hard data limits

`tools/audit_original_content.py` verifies the original APK SHA-256, reads its
embedded English project manifest and checks candidate ZIP entries by declared
size and MD5; every match receives SHA-256. It reads archives without extraction,
contacts no historical CDN and publishes nothing. Filenames alone never establish
compatibility. Originals are not replaced with newer conflicting resources.

Across the verified 772,584,084-byte original APK and three local exported asset
packs, the 44,385 manifest entries classify as:

- 21,286 exact verified matches.
- 4,955 absent paths.
- 18,144 paths with different bytes or sizes.

The declared total is 5,906,894,461 bytes; bundled ZIPs and individual entries may
overlap, so that is not a unique installed/download size. The audit preserves every
missing/different path and source archive hash. It is not a complete distributable
original resource set. A complete exact restoration requires those unavailable
original bytes or an explicitly documented compatible replacement approach.

Read-only Supabase inspection found no content_releases rows and zero content_files.
The separate existing PNG content_assets service has 12 active assets totaling
2,131,036 bytes. The database contains 6,096 quest items, 1,532 drop records and
15,616 reward-content groups; their presence does not establish correct server
probability units, battle validation or payout rules. Unknown flatbuffer fields
must be resolved before treating those rows as authoritative reward logic.

## Validation

47 targeted Node checks and 10 Python checks passed, including the existing Scout
ownership/transport models and new room/content audit cases. Native/DEX preservation,
unrelated ZIP payload equality, CRC, signing certificate and APK v1/v2/v3 verification
passed. Tests do not establish every game feature or absence of all future crashes.

Next integration boundary: complete native Search Number/party discovery and bind
multiplayer identity, then test two real game clients, shared battle completion and
exactly-once server rewards. Do not label this checkpoint full v2.4.0 restoration.
