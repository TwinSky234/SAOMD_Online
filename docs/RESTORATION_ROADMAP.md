# SAOMD Restoration Roadmap

Updated: 2026-09-30 SGT

This roadmap separates the historical version labels from the current restoration milestones.

- v0.5a/v0.5b are the standalone/backend client generation.
- R5 is the current ownership/restoration architecture.
- M8, M9, M10... are feature milestones.
- R1/R2/R3 inside a milestone are implementation/test revisions, not whole-game version numbers.

## v0.5a — Standalone backend foundation — DONE

- Personal backend replaces the discontinued service for the restored build.
- Persistent player registration/identity and read-only player state are available.
- The game can boot through the standalone path and reach Town.
- This remains the foundation for later milestones.

## v0.5b / R5 — Correct owned-character architecture — MOSTLY DONE

- Do not present the old offline 952-character roster as player ownership.
- Backend ownership is authoritative.
- Current Android baseline shows only owned starter Kirito when the backend inventory contains one character.
- Kirito is still level 70 for now; level 1 is intentionally postponed until the higher-priority game loop is stable.

## M8 — Standalone original Scout / gacha — CURRENT

M8-R1:
- First standalone Scout startup integration.
- Android evidence showed Scout remained locked because native Scout hooks armed too late.

M8-R2:
- Corrected boot order so native Scout/footer hooks arm before the optional owned Java bridge.
- Verified on BlueStacks 5595: original Scout button is unlocked and clickable.
- Pressing Scout enters the original Scout scene.
- Android trace then showed the scene opens but the banner/list is blank.

M8-R3:
- Keep the successful R2 unlock.
- Restore the proven default Scout list-population path.
- Treat early Java readiness as non-fatal.
- Add a non-charging read-only fallback so a successfully opened Scout scene should not remain black merely because the live quote is unavailable.

M8 completion target:
Town -> Scout -> default banner -> 1x/11x draw -> correct wallet change -> pulled character becomes backend-owned and native-owned -> restart -> ownership persists.

Remaining M8 validation:
- default banner/list/art/name/price rendering;
- one-pull and eleven-pull confirmation;
- durable request-key and no-double-charge behavior;
- newly pulled native character append/readback;
- duplicate/copy handling;
- restart persistence;
- continued exclusion of the offline 952 roster.

## M9 — Original SAOMD in-game update/download system

Goal: restore the original game's update/download experience rather than requiring routine APK replacements.

Target flow:
Launch -> compare personal content revision -> original SAOMD update/download screen -> show size/progress -> download -> verify -> activate -> continue game.

Research inputs already present include the original InstallTimeAssetPack and tables such as tips_download.bin, asset_hash.bin, ui_file.bin and ui_text.bin. The exact original update route/progress callbacks still need tracing.

Routine compatible content should eventually be delivered through this system. Native/Java engine changes may still require a signed APK update.

## M10 — Migrate the EXISTING historical Scout work into standalone SAOMD

This is NOT a new recovery of historical banners.

Earlier Live Scout v3.x work already recovered/indexed a large historical Scout catalogue, artwork/title metadata, release scheduling, historical modes and Step-Up research. That work used the older PC/bridge architecture.

M10 means adapting/reusing that already-recovered catalogue and scheduling work on top of the standalone M8/M9 architecture so historical banners can appear without the permanent PC bridge.

## M11 — Full character/inventory gameplay integration

- Complete native/backend owned-character reconciliation.
- Stable local/backend IDs.
- Duplicate/copy handling.
- Party selection and character detail compatibility.
- Equipment/skill/ability associations.
- Starting-level/evolution/rarity rules.
- Revisit starter Kirito level 1 after the core systems are stable.

## M12 — Quests and events

- Story/event quest restoration.
- Quest progress and clear rewards.
- Event scheduling.
- Relevant AP/stamina behavior.
- Backend persistence and original event assets where supported.

## M13 — Solo ranking

- Private-server ranking event stages.
- Score submission and validation.
- Leaderboards.
- Event start/end scheduling.
- Ranking rewards.
- No dependency on the discontinued original servers.

## M14 — Missions, login rewards and campaigns

- Daily/weekly/event missions.
- Login bonuses.
- Campaign rewards.
- Diamonds/items and scheduled server-driven rewards.

## M15 — Shops, exchanges and private game economy

- Event exchanges and item shops.
- Upgrade/equipment materials.
- Server-owned balances and reward transactions.
- Do not reconnect the original real-money Bandai payment system.

## M16 — Account/save/transfer system

- User-facing player code.
- Recovery/transfer/backup flow.
- Multi-device support if desired.
- Stronger backend/native-save reconciliation while keeping private credentials hidden.

## M17 — Broader original content restoration

- More historical events and campaigns.
- Town variations and announcements.
- Event-specific UI/assets.
- More quest/collaboration/content mappings where original data is available.
- Prefer delivery through M9 rather than repeated APK rebuilds.

## M18+ — Polish / private-server release quality

- Reduce temporary diagnostics.
- Startup and recovery improvements.
- Content rollback and compatibility checks.
- Backend administration and scheduling tools.
- Long-term save safety.

Long-term target:
Install SAOMD once -> launch the original game -> original update UI handles compatible content -> original Town/Scout/Quest/etc. -> personal backend provides the live service.
