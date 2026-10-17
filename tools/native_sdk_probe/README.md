# Actual SAOMD native SDK compatibility probe

Tested on BlueStacks 5595 on 2026-10-17 using a separate Android package,
`com.saomd.photoncompat`, with two synthetic native clients. No game boot,
database API, private account files, Scout, purchases or rewards are involved.

Both clients used the Photon SDK inside the SHA-256-pinned P4.48.69 ARM64 native
library. They authenticated to the user's Photon app, selected Asia, created/joined
one hidden two-player room, and received reliable event 190 in both directions.
Each received payload was checked as a scalar int32 with value 424242. Both room
views reported two players. Both clients reached disconnected state 1 after
calling the actual SDK disconnect method and servicing cleanup.

Only the isolated copy's exported JNI_OnLoad name is changed to XNI_OnLoad so the
Android loader does not run game JNI registration. Every native instruction,
including Photon, remains unchanged. A synthetic void Listener vtable records SDK
callbacks; it does not override SDK state or pretend network operations succeeded.

`build.py --source PATH_TO_PINNED_P44869_ARM64_APK` prepares and signs this separate
test APK using the installed Android SDK and JDK. It never installs it. It reuses
the user's local Gadget binary, does not redistribute that binary, and generates
a separate local test signing key. Generated APKs and keys are ignored by Git.

The pass is transport/SDK compatibility evidence. It does not validate native game
PartyNetwork callbacks, game-specific event data, two complete game clients, battle
synchronization, account authentication, quest start/save or rewards.
