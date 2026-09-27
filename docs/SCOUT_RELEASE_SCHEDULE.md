# Scout release schedule — v3.4.0

Dream Stage Collaboration is the permanent Personal Scout, first in the live list.
It uses the supplied Dream Stage image and the existing Personal Scout pool and
prices (25 for one, 275 for eleven). The artwork does not imply a collaboration-only
character pool. It remains present even when scheduled event banners are active.

Edit `catalog/scout_release_schedule.json`. Every recovered Scout ID has its own
entry. Set **both** `starts_at` and `ends_at` to ISO 8601 timestamps with explicit
timezones, for example `+08:00` for Singapore. Start is inclusive; end is exclusive.
These are personal-server rotation dates, independent of original historical
release dates, pool completeness, mode and prices. No dates have been invented:
all 539 entries initially have null dates, so the initial live list is Dream Stage only.

An example window (illustration only, not enabled by this document):

```json
"20011": {
  "name": "Start Dash Scout — Launch Event",
  "starts_at": "2026-10-01T10:00:00+08:00",
  "ends_at": "2026-10-08T10:00:00+08:00"
}
```

Missing either date, a future start, or an expired end hides that banner. A schedule
does not enable an incomplete/disabled backend pool. All currently scheduled and
backend-enabled banners appear together, without live paging. `-ArtPage` is ignored
in live mode; it remains available for the separate artwork-only preview tool.

The host filters dates before requesting Step-Up quotes. Reopening Scout refreshes
availability; a new draw after expiry is blocked even if an old banner remains on
screen. After editing the schedule, restart the helper so configured identities are
reloaded. The helper uses the PC clock; keep the PC time correct. This is helper-side
rotation, not a change to the direct backend API's active flags.

Extract the complete overlay into the existing helper folder. The PowerShell
launcher copies `assets/dream_stage_default.jpg` onto the selected emulator before
launch. It does not reinstall the APK or asset packs. Keep `scout-live-journal.sqlite`
and its WAL/SHM companions. An interrupted draw's journal remains intact across a
schedule change; if its banner expires before delivery, restore that banner's window
and retry the same count to finish the existing request before starting another.

Native Dream Stage image rendering and the revised list still require a device
capture. The processing overload reported by the user motivates rotation; a precise
native crash cause has not been independently established.
