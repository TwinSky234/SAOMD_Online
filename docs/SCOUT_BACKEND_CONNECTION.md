# Hosted Scout connection preflight and draw journal

The 20260925-161936 capture and three screenshots confirm v3 renders Kirito's
variant-4 illustration in the reveal and result, and fills seven animation
slots with bundled story images. These are replacement stills, not original
Scout artwork. The immediate inventory/wallet comparison remained unchanged.
The rejected eleven-pull and repeat-single attempts are existing fixture limits.

Hosted read-only verification found account TwinSky234 at 10000 diamonds,
zero inventory rows and zero draw rows. The personal banner is active at 25
per pull. This does not prove the user's PC can authenticate to the backend.

## Windows connection check

Extract downloads/SAOMD-Scout-Backend-Check-v1.zip into the existing helper folder.
Run python tools/check_scout_backend.py --capture scout-art-fix-20260925-161936.jsonl
--output backend-check.json (all on one command line). Supply the PRIVATE BACKEND
player token at the hidden terminal prompt, not the Gadget token. Never send the
token in chat. The script uses only three authenticated GET requests to the
fixed HTTPS project URL and refuses redirects. It checks account identity, the
complete inventory snapshot, banner price and pool overlap against the runtime
capture. It never POSTs, updates a save, prints a token or writes one to disk.
The output contains counts, prices and unverified master IDs, not credentials.
The capture is a historical snapshot; live integration must capture fresh state.

## Persistent request journal

tools/scout_draw_journal.py is a host-side SQLite primitive, not yet wired into
the Android client or HTTP draw submission. Persist intent with begin() BEFORE
submitting POST. Reuse its returned request_key on retries, including after
network timeouts. Only one pending request per account/device is allowed;
a different banner/count is rejected until that pending request is resolved.
Persist the authenticated server response, then the entire prepared result and
ID mapping in the prepared field BEFORE native delivery. Saved results are
immutable. Acknowledgment is allowed only after preparation; acknowledge only
following a separately verified native delivery outcome. Restart reads replay
the exact saved preparation rather than recomputing newness from later state.

This does not itself provide exactly-once native inventory application. The
server must enforce request-key idempotency, and a crash between native delivery
and acknowledgment still requires client reconciliation. SQLite FULL synchronous
transactions protect completed journal writes; ordinary filesystem/backup and
local user access limitations apply. No secrets belong in journal payloads.

Nine focused Python tests pass for restart/replay, multiple connections, pending
conflicts, ownership checks, ordering, immutable preparation and preflight
contract validation. Actual charged Scout completion, native inventory hydration,
wallet display synchronization and eleven-result rendering remain unfinished.
