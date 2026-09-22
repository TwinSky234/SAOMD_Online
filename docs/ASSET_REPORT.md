# Asset conversion report

Snapshot: 154 binary assets, 132 decoded, 155,046 top-level records. Source files were checked against their Git blob hashes after download. The manifest records SHA-256 fingerprints for source, canonical schema JSON and generated JSON. Canonical schema hashing ignores line endings and JSON formatting.

The seven CCZp files need container decoding before the FlatBuffers converter applies. Both stage.bin and unit.bin also fail with the uploaded original converter, confirming unresolved schema/data compatibility rather than a batch-only issue.

| Asset | Result |
|---|---|
| `area_route.bin` | missing_schema |
| `chapter_story_content.bin` | missing_schema |
| `chapter_story_effect.bin` | missing_schema |
| `enemy.bin` | missing_schema |
| `guild_item_effect.bin` | missing_schema |
| `instant_item.bin` | missing_schema |
| `preload_announcement_policy.bin` | unsupported_container |
| `preload_localization_error.bin` | unsupported_container |
| `preload_localization_info.bin` | unsupported_container |
| `preload_se.bin` | unsupported_container |
| `preload_special_pattern.bin` | unsupported_container |
| `preload_ui_file.bin` | unsupported_container |
| `preload_ui_text.bin` | unsupported_container |
| `sheet_table.bin` | missing_schema |
| `special_assist_call_count.bin` | missing_schema |
| `spread_sheet.bin` | missing_schema |
| `stage.bin` | error |
| `stage_story.bin` | missing_schema |
| `story.bin` | missing_schema |
| `tower.bin` | missing_schema |
| `tower_floor.bin` | missing_schema |
| `unit.bin` | error |

Main collections: 955 characters, 2,810 equipment records, 6,096 quest records, 835 event records, 1,536 banner-image records, and 155 event-quest-score groups. Banner image references do not prove lottery pools or odds.

Unnamed `fNNN` fields are retained. Schema fields with a null type are omitted and listed per file. A decoded record count is not proof that every unnamed field has a correct semantic interpretation. Original binaries remain authoritative.

Local validation: 18 tests passed; two native-PostgreSQL concurrency tests were skipped under PGlite. All 132 decoded files imported, producing the counts above. GitHub CI runs the entire suite on PostgreSQL 17.
