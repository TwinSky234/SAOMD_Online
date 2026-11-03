# Test51 skill progression candidate

The saved iOS characters had three zero native Sword Skill ranks. This candidate initializes missing starting rank to 1, preserving higher existing ranks, character progress, materials, wallet, selected formation, members, favorites and equipment assignments.

Original attribute-board reads, single unlocks and bulk unlocks now use authenticated saved progress rather than DummyDriver all-released records or empty return methods. Materials and minimum levels come from recovered hash-pinned masters. The original board and unlock parsers/consumers update their native UI; protected native skill/stat fields are read back and checkpointed before acknowledging the transaction. Failed uncommitted upgrades can be cancelled; committed responses recover without another spend.

The recovered Skill Lv nodes are level 10, 40, 50 and 70 on boards 1/2. Skill rank is 1 plus the number of released Skill Lv nodes, retaining higher existing ranks. Unlocking only a later independent branch does not imply earlier Skill Lv nodes were acquired. Starter Kirito has SS1 at rank 1 and SS2 at rank 2, and no third master skill. Current five-star master 35001 has SS3 at rank 4, requiring three Skill Lv nodes including the level-50 node. Battle Skill nodes activate individual passive slots in order. Stat nodes add their recovered per-character amounts.

Limit-break conversion and diamond-paid ability unlocks remain excluded. This does not unlock all nodes or skip original requirements.

Validation includes real recovered board/cost tests, retry/cancellation tests, synthetic restart/checkpoint preservation tests, and execution of the original ARM64 fetch/single/bulk callbacks with real character masters. Physical phone verification remains pending until a compiled candidate is installed. No account reset or phone save editing is performed by development tests.

New-device note: the existing thin IPA relies on separately provisioned resource files. A complete current fresh-device resource installer is not yet verified; old Test6 is not the recommended new-player release.
