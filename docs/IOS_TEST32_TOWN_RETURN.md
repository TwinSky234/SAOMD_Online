# Test32: retain verified Town promotions across scene return

The user clarified that the Town banner appears initially, then disappears
after visiting another screen and returning. Test31's physical logs established
that both scheduled images exist with valid hashes, the catalogue request
succeeds and two stable presentation records exist. The missing distinction
was rebuilding a Widget from an empty/reset native vector versus retaining the
last authenticated, still-active promotion set.

The Town service now publishes its verified rows to the runtime before invoking
the original parser's callback. That ordering also covers reentrant Widget
construction triggered by the callback. The cache contains private value copies,
is bound to the authenticated owner and only supplies unexpired rows. An empty
verified schedule stays empty. The existing Widget-init observer uses that
cache for the new Widget, independently of a transient original vector. The
original banner layout, rendering routine and click handler still execute.
No new graft hook or save/formation change is required.

New counters report cache use, empty native inputs, and latest input/display
record counts. Tests reproduce a scene return with an empty native input,
record lifetime, expiry and empty-schedule handling. Local C++ tests and the
unchanged ARM64 parser/filter/copy/delete proof pass. This is a candidate repair
for the reported return path; physical display validation remains pending.

Weapon capacity200, delivered equipment and both11x rollout gates are retained.
The user clarified that the missing Scout animation followed closing/restarting
the app while connecting. Existing delivery recovery deliberately avoids
replaying a grant merely to show animation; no reward should be regranted.
The animation on an uninterrupted draw remains unverified and is deferred at
the user's request. Existing weapon artwork placeholder is unchanged.
