# V42 renderer JNI binding test

V41 has demonstrated correct mutual Town avatars, but the user needed about
seven retries. Startup/reconnect stability is not accepted.

V42 forwards all 13 original Cocos2dxRenderer native methods through typed C JNI
wrappers and RegisterNatives. The existing five init/render/lifecycle wrappers
are retained; the eight touch, key and text callbacks now use the same explicit
binding route. Signatures were read from the preserved classes.dex and all eight
new entrypoint prefixes verified against the pinned original ARM64 library.
This tests a remaining legacy native-lookup path; it does not establish that
path as the cause of the new-GL-thread crashes.

Original functions execute with their original JNI environment, class, input
references, float arguments and return values. No input text is retained or
logged. The V41 peer metadata and Town v4 namespace remain unchanged.

Compiled ARM64 tests verify both current environments, float argument registers,
array references, both boolean results, null/non-null string references, all 13
compiled RegisterNatives names/signatures, and identity readiness/ownership
preservation in four arrival-order/boundary scenarios. Targeted JavaScript and
13 Python compatibility/content tests pass. Signature v1/v2/v3 and alignment
verify. The split installed on 5595 with existing app data; 5555 retains V41.

Signed split SHA-256:
86f36cd52e7c2e8808f08e03ff8f7f9c6e2c097bc6c3993e7dcf651c65393e57
Native bridge SHA-256:
fb121a9dd400e9c86e87499d542dd79ce5b26e56ddb1cacdcce94cf71b701026

Initial live sample: 5595 PID 24339, GL thread 24391. All 13 methods registered
13:07:12.691, Town entered on the first title tap, and both native PlayerObjects
were present by 13:07:57.868. Peer ID 4/master 143003 matched 5555's newly
selected bow character; 5595 retained ID 20/master 226010. Home/resume at
13:09:02 completed all original pause/surface/resume callbacks, with the same
process and GL thread. This bounded sample does not exercise a recreated GL
thread and does not prove the retry crash fixed.

No save clearing, account reset, Scout draw, reward grant or database/API
redeployment occurred. Complete original multiplayer and onboarding are not
accepted by this checkpoint.


Town reconnect sample: the original blank-destination Move control was pressed
at approximately 13:10:29. The same 5595 process/GL thread completed disconnect,
reconnect and original join callbacks at 13:10:33 (errorCode 0), with two distinct
actors and no zero or duplicate IDs. Peer profile/character reconstruction
finished by 13:10:39.513, returning to two PlayerObjects. 5555 independently
observed leave/rejoin and rebuilt its matching Asuna peer. This reconnect did
not recreate the GL thread, so the earlier rendering-thread fault is still
unresolved. 5595 remains on V42; 5555 remains on V41.
