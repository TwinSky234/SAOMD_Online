# Test47: weapon result category and guide persistence

Test46's delivered tutorial weapon is already saved. This update preserves the
account, name, native weapon identity, wallet, selected formation and members.
It contains no reset marker and does not grant another tutorial weapon.

## Original executable evidence

The pinned build609 executable SHA256 is
`30e8c558f98cb9aa59d932324c10f21e8349ecc051e716edbc0d7820f7dd1d3e`.

* `EquipmentLotteryResultOnceUI` at `729e0c` selects Equipment display `1f51d8`
  for result `item_type=2`; type1 selects generic Item display `1f59a4`.
* Animation selector `345bb0` likewise uses Equipment lookup `ca94` for type2.
  Passing the delivered equipment master1300103 as type1 searches Item masters,
  finds no entry and dereferences null at `345e38`. This reproduces a concrete
  crash path without removing any resource. A fresh Test46 crash report was
  unavailable, so this is not presented as a symbolicated phone crash.
* Lottery types1 (paid) and5 (tutorial) are distinct from the result item enum.
  The original grant consumer `434230` still constructs one/eleven equipment
  instances correctly with result type2; existing gear and characters survive.
* Original tutorial result handler `263040` sets `tutorial_clear_state_15=true`.
  The original final-step table `edf25c` assigns type15 step1. Refresh `555300`
  resets non-opening local step counters to zero. Requiring step15>0 would
  therefore lose a completed draw at refresh.

## Changes

Both paid and tutorial result payloads now identify weapons as Equipment (2).
The existing UI-only recovery presenter uses the same corrected conversion;
it never invokes the grant consumer a second time.

The startup ledger records tutorial15 step1/clear only when the original local
clear flag is true, a validated same-owner free-equipment receipt is DELIVERED,
the original guide version1 was started, and its exact native equipment ID and
master remain in that player's inventory. A receipt alone cannot clear a guide.
This repair writes only the tutorial ledger. It does not equip, level, append,
replace, debit, change formations, or mark later equipment guides complete.

## Verification and limits

`verify_ios_weapon_result_routing.py` executes the original result selector and
animation lookup against original IPA masters: type1 reproduces the null Item
lookup; type2 reaches the existing encrypted Equipment text. Rendering and
physical animation playback are not emulated. The original handler's type15
clear write and final-step value are also checked.

Original consumer checks execute real native equipment construction/stat refresh
for tutorial single and paid eleven draws. Apple host tests cover the produced
category, free/paid conversion, same-owner receipt recovery and refusal of
foreign, paid, unfinished, missing, duplicated or substituted equipment claims.

Physical follow-up: install over Test46 with the same iloader identity; keep the
current save. Return to Town, follow any next equipment guide, then revisit Town
and reopen the app. The free weapon Scout should not repeat. For a subsequent
weapon draw, let the full animation finish and check its real artwork/details.
Do not reset or make another free grant solely to test the animation.
