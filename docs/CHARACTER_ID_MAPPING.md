# Character ID reconciliation planner

`tools.reconcile_character_ids.plan` is a pure, tested component for the future client bridge. It does not call the API, persist files, modify the database, patch the APK, or change a save. It plans identity only; it does not construct characters or reconcile progression.

The backend's `native_id` and the offline game's owned ID are independent namespaces. A server result must not be forwarded unchanged when the local inventory already uses that numeric ID for a different master character.

The planner accepts:

- An actual local character inventory, represented by `id` and `master_character_id`.
- A complete authenticated `/v1/player-state` snapshot.
- The previously persisted mapping for this device profile and server account, if any.

It matches a server character to a local character by master ID. Existing local IDs are retained. New masters receive IDs above the greatest observed local ID or previously reserved ID. Server entries absent from a later snapshot remain reserved so an older retry response cannot have its ID reassigned. Bindings are not proof of current ownership.

The result has scope `character-id-map`, the server player ID, a high-water mark, and bindings containing `server_id`, `character_id`, and `client_id`. Calls do not mutate their inputs. Repeating the same inputs with the previous result produces the same mapping.

An empty backend account leaves the offline inventory untouched. Matching an offline character does not authorize copying server level 1 over its offline level 100, importing it into backend ownership, or treating a server `is_new` flag as new-to-device. Those progression and presentation decisions remain separate unfinished work.

Ambiguous duplicate masters or owned IDs, account mismatch, reassigned server IDs, changed local bindings, incomplete snapshots, and signed-32-bit ID exhaustion are rejected. The planner supports one local object per master; it does not silently collapse multiple local copies.

## Example (synthetic IDs)

| Master | Local owned ID | Server owned ID | Planned client ID |
| --- | --- | --- | --- |
| 100 | 1 | absent | preserved locally |
| 200 | 2 | 1 | 2 |
| 300 | absent | 2 | 3 |

## Integration still required

A bridge must capture and validate the actual local inventory, keep mapping state per device profile and server account, and persist the complete candidate mapping atomically before exposing results. Losing a mapping after emitting results requires explicit recovery; silently starting a new mapping is unsafe. On restart the bridge must restore or rebuild the same native objects under their reserved IDs before delivering retries.

Snapshots and draws must be serialized. The current snapshot format has no revision counter and this planner cannot distinguish an old response from a fresh one. The caller must also establish that a snapshot is from the authenticated account; validation alone is not authentication.

The bridge must translate both result identity fields (`user_data_id` and `id`) consistently, validate the master identity, and use the mapping wherever an owned-character reference is exposed. Existing equipment and party references must continue pointing to the original local objects. No such runtime adapter is enabled yet.

`offline-roster-candidate.json` can supply synthetic simulation inputs, but its static derivation does not make it a verified device capture. Do not use this planner to overwrite saves or infer that scout is already operational.

Validation: `python -m pytest tests/test_character_id_map.py -q` covers collision handling, repeatability, input immutability, empty accounts, retained reservations, conflicts, and numeric exhaustion.
