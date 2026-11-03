# Test51 skill progression candidate

The saved iOS characters had three zero native Sword Skill ranks. This candidate initializes missing starting rank to 1, preserving higher existing ranks, character progress, materials, wallet, selected formation, members, favorites and equipment assignments.

Original attribute-board reads, single unlocks and bulk unlocks now use authenticated saved progress rather than DummyDriver all-released records or empty return methods. Materials and minimum levels come from recovered hash-pinned masters. The original board and unlock parsers/consumers update their native UI; protected native skill/stat fields are read back and checkpointed before acknowledging the transaction. Failed uncommitted upgrades can be cancelled; committed responses recover without another spend.

The recovered Skill Lv nodes are level 10, 40, 50 and 70 on boards 1/2. Skill rank is 1 plus the number of released Skill Lv nodes, retaining higher existing ranks. Unlocking only a later independent branch does not imply earlier Skill Lv nodes were acquired. Starter Kirito has SS1 at rank 1 and SS2 at rank 2, and no third master skill. Current five-star master 35001 has SS3 at rank 4, requiring three Skill Lv nodes including the level-50 node. Battle Skill nodes activate individual passive slots in order. Stat nodes add their recovered per-character amounts.

Limit-break conversion and diamond-paid ability unlocks remain excluded. This does not unlock all nodes or skip original requirements.

Validation includes real recovered board/cost tests, retry/cancellation tests, synthetic restart/checkpoint preservation tests, and execution of the original ARM64 fetch/single/bulk callbacks with real character masters. Physical phone verification remains pending until a compiled candidate is installed. No account reset or phone save editing is performed by development tests.

New-device note: the existing thin IPA relies on separately provisioned resource files. A complete current fresh-device resource installer is not yet verified; old Test6 is not the recommended new-player release.

Compiled candidate: `SAOMD-iOS-Test51-SkillUnlocks-unsigned.ipa`, build60956, 16,661,155 bytes, SHA256 `3ae71ec9f6b2515c6f720c7ecf5b009f6c0dfa2f2ca74663230eeda0876c11b1`. Apple run41711354727 compiled native source fe6d612138703adb1eb86a64b5aa9c051a5b1c9f with103 passing groups. Gameplay projection56 assertions and retained callback28 assertions passed;25 backend tests and144+144 ARM64 signed-hook reader/trampoline cases passed. The live gameplay service is version7, and new ability rows remain empty until this client enrolls them. No phone save was modified during packaging.

Current-device test: install over the existing app with the same iloader account; leave Town idle for30 seconds for missing-rank recovery. Check SS1 in an easy quest, then an affordable level-eligible attribute node and its saved result after restart. SS2/SS3 are not globally granted. The thin update is for devices whose static resource cache is already provisioned; do not present it as a standalone new-player installer.
