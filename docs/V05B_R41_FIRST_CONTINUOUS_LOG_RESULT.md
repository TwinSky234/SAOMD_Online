# R4.1 first continuous runtime result

## R4.1 FIRST ACTUAL CONTINUOUS TRACE COMPLETE — 2026-09-29 07:37 SGT

User uploaded SAOMD-R41-Scenes-20260929-073244.log, SHA256 267b7c54e0492510116e4976a7204cb29c36302cfdadb3734a6e73f008bbc224. Parsed all150 sequential aggregate bins from PID11564, trace-started07:32:58.663 to trace-finished07:35:28.667, elapsed150006ms, overall-time-cap. Exactly18 observed/classified callbacks, zero suppression/capping, 12 nonzero bins. Site totals: 0xE91590=3, 0x11B4C40=7, 0x11AA35C=4, 0x11AC684=4. No unknown/external return categories. Continuous trace functioning; installed R4.1 should NOT be rebuilt/reinstalled.

Manual markers TownReady07:33:16.503, PartyReady07:33:30.073, BeforeMemberSelection07:33:43.113, MemberSelectionReady07:34:00.853, TownReturnReady07:34:12.989. Bin51 ended07:33:49.783 and contains 0x11AA35C once and 0x11AC684 once, inside explicit before-tap/after-render Member Selection interval. This corroborates earlier original R4 timing association. It does NOT prove exclusive scene ownership, vector contents, or safe projection hook. Later matching cycles after final marker lack action labels; ask whether user repeated navigation before attributing them.

Also actual AndroidRuntime FATAL EXCEPTION growthbeat-thread at07:32:59.085, GrowthbeatException Failed create HttpURLConnection, SAME PID11564. Unlike bare crash-buffer header, this is a real exception record; however same PID continues observer bins through normal finish. Do not infer process termination or claim harmlessness. Ask whether game stayed open/responded normally; investigate existing Java exception handling if necessary, without broad network/security changes. Full evidence in docs/V05B_R41_FIRST_CONTINUOUS_LOG_RESULT.md.

NEXT: clarify later unmarked navigation and observed responsiveness, then focused source analysis of the two correlated native functions and their UI vector use before any further observer/projection design. Preserve native952 local objects, backend registered starter and Scout OFF. No roster patch or new installation authorized by this log.


## Nonzero intervals

| Bin | End time (SGT) | Calls |
|---|---|---|
|24|07:33:22.727|E91590 + 11B4C40|
|51|07:33:49.783|11AA35C + 11AC684|
|68|07:34:06.817|11B4C40|
|97|07:34:35.865|E91590 + 11B4C40|
|102|07:34:40.873|11AA35C + 11AC684|
|105|07:34:43.878|11B4C40|
|132|07:35:10.917|E91590 + 11B4C40|
|133|07:35:11.918|11AA35C|
|134|07:35:12.920|11AC684|
|138|07:35:16.926|11B4C40|
|145|07:35:23.936|11AA35C + 11AC684|
|146|07:35:24.938|11B4C40|

Each listed site has one call in that bin. All remaining138 bins have zero calls. Bin51 spans elapsed50120–51121ms after observer start; timestamps are aggregate report times, not exact individual callback times. The entire bin falls inside the explicit Member Selection markers. Bin24 is between TownReady and PartyReady; bin68 is between MemberSelectionReady and TownReturnReady. These are interval correlations, not inferred scene labels. Bins97 onward have no corresponding later action markers.

## Startup exception

The uploaded log records a Growthbeat background-thread exception in BaseHttpClient.generateHttpURLConnection, request/post, model.Client.create, Growthbeat$1.run and ThreadPoolExecutor. No underlying cause chain is shown. Network-policy, hostname, TLS and observer causation cannot be established from this stack alone. Same native PID11564 continues logging for the whole150-second trace; manual scene markers are separate shell-log processes and do not independently prove which UI process was visible. Confirm user-observed behavior.

## Interpretation

Continuous instrumentation has removed the intentional R4 sampling gaps and captured more evidence, with no count truncation. The previously observed pair now aligns with an explicitly bounded Member Selection transition. Global roster replacement is still unjustified: observation reads only return addresses and counts, not roster identity or object lifetime. Existing installed source already supplies the needed accessor timing evidence; do not repeat installation. Next examine correlated functions using existing static-analysis artifacts and clarify unmarked actions before designing narrower diagnostics or UI-only owned projection.
