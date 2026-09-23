# Asset conversion report

Snapshot: 154 binary assets, 139 decoded, 155,336 top-level records. Source files were checked against their Git blob hashes after download. The manifest records SHA-256 fingerprints for source, canonical schema JSON and generated JSON. Canonical schema hashing ignores line endings and JSON formatting.

The seven CCZp files now decode using the build 555 container key, followed by the supplied FlatBuffers schemas. These add 290 records locally; the live database still contains the previously imported 155,046 records. Both stage.bin and unit.bin also fail with the uploaded original converter, confirming unresolved schema/data compatibility rather than a batch-only issue.

| Asset | Result |
|---|---|
| `area_route.bin` | missing_schema |
| `chapter_story_content.bin` | missing_schema |
| `chapter_story_effect.bin` | missing_schema |
| `enemy.bin` | missing_schema |
| `guild_item_effect.bin` | missing_schema |
| `instant_item.bin` | missing_schema |
| `preload_announcement_policy.bin` | decoded (CCZp) |
| `preload_localization_error.bin` | decoded (CCZp) |
| `preload_localization_info.bin` | decoded (CCZp) |
| `preload_se.bin` | decoded (CCZp) |
| `preload_special_pattern.bin` | decoded (CCZp) |
| `preload_ui_file.bin` | decoded (CCZp) |
| `preload_ui_text.bin` | decoded (CCZp) |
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

Validation: GitHub CI passed 20 Python tests against PostgreSQL 17 and 12 Edge API tests (one Python-specific fault-injection test skipped for Edge). Native concurrency checks passed. All 132 decoded files / 155,046 records are imported into the hosted Supabase project; per-source counts match the manifest. Fourteen live API checks passed, including retry/concurrency behavior and player isolation. See [deployment results](DEPLOYMENT.md).
