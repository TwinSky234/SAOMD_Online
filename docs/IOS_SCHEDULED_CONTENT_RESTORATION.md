# Scheduled iOS content, 1 November 2026 SGT

The requested release contains the original main story, required permanent Extra
Quests and the original new-player sequence. Historical event stories, seasonal
quests, ranking quests, timed exchanges and Scout banners are available only
during their configured Supabase windows. An archived asset is not an event
activation, quest unlock, clear or reward receipt.

The full 41,905-file inventory is an archive for dependency recovery, not the
default download. Shared models, maps, textures, UI and master data must be
assigned to verified packs before removing event-specific cache files. Resource
ownership and dependency boundaries cannot be inferred from filename alone.

## Implemented in this change

- Private `ios_content_packs` and `ios_content_pack_files` tables, with RLS and no
  direct anonymous or authenticated table access. No account tables are changed.
- `saomd-ios-content-plan` selects compatible published revisions, uses database
  time, applies start-inclusive/end-exclusive windows, and rejects missing or
  unverified dependencies and dependency cycles. Permanent core/tutorial/main/
  required Extra packs are separate from dated event/Scout/ranking/exchange packs.
- Shared identical files are deduplicated. Conflicting active hashes are a
  release error. Matching verified cache files do not require a transfer.
- Seven tests cover SGT/UTC boundary equivalence, expiry, missing/cyclic/shared
  dependencies, build compatibility, incremental downloads and path validation.

The live endpoint returned HTTP 200 with zero packs/files and `release_ready:
false`. No content packs have been published. Gateway JWT verification remains
enabled. This is resource-selection infrastructure, not an active native
downloader, event-menu integration or a new IPA.

## Deployment incident and recovery

The initial deployment accidentally reused the existing `saomd-content` name,
replacing the Android content handler with the new planner (version11). This was
an error. The planner was moved to the distinct `saomd-ios-content-plan` endpoint.

The existing public Android `/manifest` and `/asset?path=...` contract was
reimplemented from the checked-in P4.26 client and existing content tables and
deployed as version12. This is a compatibility repair, not a byte-identical
rollback to the unavailable previous handler source. The original client makes
these requests without a player bearer; the public read-only behavior was
restored. All twelve current PNG files (2,131,036 bytes) were downloaded in
memory and verified against the returned sizes, SHA-256 values and PNG headers.
No phone cache, account, formation, wallet, progression or existing content row
was modified by this repair. Only known client download routes are verified.

## Required before a phone update

1. Recover exact base/tutorial/main/Extra and event resource dependencies; publish
   immutable versioned manifests and their verified resource bytes. Configure
   event dates from the chosen Supabase schedule, without fabricating old dates.
2. Connect the original DownloadLayer lifecycle and progress callbacks to the
   selective download queue. Its existing helper has no live runtime caller.
   Show actual file/byte progress and tips; verify/install atomically, resume
   failures, skip cached files and refresh dated manifests on Link Start and
   relevant feature entry. Never fabricate a completed native download event.
3. Restore fresh-account name entry, opening training/story, free beginner Scout,
   Party guide and saved continuation through original callbacks. Name saving
   and tutorial helper code exist, but the complete fresh flow is not connected.
   Returning accounts must retain their saved tutorial/quest state and formation.
4. Filter native event/story/ranking/exchange menus from the same schedule;
   possession of cached expired assets must not make those events available.
5. Connect verified per-run reward grants to result chests and inventory receipts,
   then display only actually granted loot. Preserve idempotency on retries.
   Original random-drop roll semantics and some key rules remain unverified.
6. Finish player-rank receipt/native refresh wiring using the separately
   authorized approximate rank policy. Character EXP sharing is still subject
   to the user's verified-only rule.

No claim is made here that ranking, exchange, random drops, result chests or the
full original startup sequence are restored. No obsolete resources are deleted
until a complete dependency/retention manifest is validated.
