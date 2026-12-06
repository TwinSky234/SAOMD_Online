# Test 49 rank progression, 4 November 2026

The offline result driver at `0x1d5630` fills its past/after rank with 255.
The private account retains its own rank, but previously had no per-run EXP
settlement. Test 49 adds original quest/start and result hooks, a durable
owner-bound completion journal, and the authenticated `saomd-rank` service.

Quest EXP comes from the original hash-pinned quest-level master. Rank costs
use the previously authorized `private-rank-estimate-v1` reconstruction;
they are not verified official thresholds. Success awards once per run.
Retries reuse a receipt, while a genuinely replayed quest has a new run ID.
Failures award zero. Old clear records are not converted into invented runs.

The service writes only rank policy, run receipts and player rank/EXP. Native
projection changes only the result's two rank structures and the current
profile's four rank fields. Witnesses check formation and other profile fields.
Character level, inventory, wallet, quest clears and party capacity are unchanged.

## Build and verification

- Native source: `14b20731dfdba30385c338398f3923b58c0880dc`.
- macOS run: https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41682055862
- Native host checks: 820 assertions passed, with address/undefined-behavior sanitizers.
- Seven Node tests passed for rank boundaries, retries, ownership and rollback.
- Deno type checking passed; deployed function version 2 rejects unauthenticated
  and unknown-token requests with 401. New tables have RLS and no public access.
- Actual compiled hook reader/trampoline verification passed for 68 hook sites.
- The original RealDriver rank parser and offline placeholder instructions were
  verified against the original executable.
- Build 60954 keeps the existing app bundle and resource cache, with no reset marker.
- IPA: `SAOMD-iOS-Test49-RankProgression-unsigned.ipa`, 16,602,752 bytes.
- SHA256: `e1c8cf7c14e8dfa9a91a373f60894fab931621ad2c0c5b590df533d555986ba9`.

The owner's stored account remains rank 1 / EXP 0; deployment creates no runs or
rank policy rows. A real iPhone quest completion has not yet been verified.
Install over the existing app with the same sideloading identity. Finish Horunka
Normal twice (45 EXP each); the reconstructed curve reaches rank 2 at 90 EXP.
Check result and Town agreement, then reopen and verify persistence. Diagnostic
`account_menus.quest_rank` records starts, results, saved receipts and projections.
