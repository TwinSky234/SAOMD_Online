# Test52 attribute-board loading repair

Test51 delivered and acknowledged starting skill rank 1 on both existing iOS accounts, but the iPad recorded eleven board fetches and eleven failures with no node unlock. Its native checkpoint retained active ranks [1,1,1], and the server had no pending ability receipt. This distinguishes the failed board loader from the successful starting-rank repair.

The original fetch parser at 0x5b8a78 calls its callback dispatcher at 0x1dcecc with only (AbilityBoard*, bool). Test51 incorrectly supplied the reward-claim three-argument carrier and required an undefined third argument to equal HTTP200. The repaired typed carrier accepts exactly the two original arguments, retains the original callback across the HTTP request, and transfers the original Board to GameApi once. Original single/bulk update contracts remain unchanged.

A new sanitizer-backed host regression exercises the original two-argument parser shape, retained callback lifetime, no-status success, failed delivery, absent callback and repeated-delivery handling. The ARM64 proof poisons the unrelated third register during fetch and still loads the original board successfully. Diagnostic status now includes fetch phase and backend error code.

Level, parent-node and material requirements remain enforced. Saved starting ranks, earned node progress, wallet, owned characters, equipment and formation are preserved. This is a board-loading repair, not a grant of every attack or node. Physical verification of the repaired candidate is pending.
