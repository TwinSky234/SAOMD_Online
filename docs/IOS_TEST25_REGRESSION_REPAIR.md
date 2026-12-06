# Test25 progression and Shop repair,31October2026

USB diagnostics confirmed build60927 with the quest adapter active but no
loaded progress, eight failures and no submitted clears in the current process.
The owner-bound local clear queue still contains the completed Horunka clear
and rank/no-death objective evidence. The account and formation were not edited.

Both QuestProgressRuntime and recoverStoryClear passed expectedScope:nil to
mutatePath, which rejects nil with error117 before sending HTTP. Both call sites
now supply registered-main-story-progress. BackendTests now exercises the actual
recoverStoryClear method after a lost-reply/restart instead of manually invoking
mutatePath with a correct scope, which had hidden this integration mistake.

Projection previously preserved old DummyDriver clear counts, trophy flags and
area clear/COMPLETE flags when there was no saved proof. After an authoritative
progress read, known main-story rows now remove unearned offline counters and
trophy flags. Chapter flags require saved clears and, for COMPLETE, all three
proven objective slots. No event record, inventory or formation is changed.
Windows C++ projection tests pass, including a false12-clear fixture. Native
Foundation/recovery and device checks remain pending a rebuilt IPA. The stored
Horunka clear is retained for retry; no manual clear was injected in the DB.

Shop logs showed repeated status503. Stripe read-only retrieval confirmed the
existing free order is complete, amount_total0, currencySGD, payment_intentnull,
but payment_statuspaid. The contract rejected paid even for this fully free
order. It now accepts paid OR no_payment_required while retaining all zero
amount, line-item, owner, metadata, null payment intent and exactly-once checks.
Nine Node tests pass, including paid-status free orders, nonzero rejection and
duplicate fulfillment. Only that contract predicate changed in the current
deployed function; version4 advanced to active version5. No secret was read or
changed. No order was created, card charged, or manual wallet credit performed.
Existing-order refresh verification on the phone is pending. No reinstall is
needed for the server Shop change; quest corrections need a new native build.
