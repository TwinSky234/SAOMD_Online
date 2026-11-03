# Test52 attribute-board loading repair

Test51 delivered and acknowledged starting skill rank 1 on both existing iOS accounts, but the iPad recorded eleven board fetches and eleven failures with no node unlock. Its native checkpoint retained active ranks [1,1,1], and the server had no pending ability receipt. This distinguishes the failed board loader from the successful starting-rank repair.

The original fetch parser at 0x5b8a78 calls its callback dispatcher at 0x1dcecc with only (AbilityBoard*, bool). Test51 incorrectly supplied the reward-claim three-argument carrier and required an undefined third argument to equal HTTP200. The repaired typed carrier accepts exactly the two original arguments, retains the original callback across the HTTP request, and transfers the original Board to GameApi once. Original single/bulk update contracts remain unchanged.

A new sanitizer-backed host regression exercises the original two-argument parser shape, retained callback lifetime, no-status success, failed delivery, absent callback and repeated-delivery handling. The ARM64 proof poisons the unrelated third register during fetch and still loads the original board successfully. Diagnostic status now includes fetch phase and backend error code.

Level, parent-node and material requirements remain enforced. Saved starting ranks, earned node progress, wallet, owned characters, equipment and formation are preserved. This is a board-loading repair, not a grant of every attack or node. Physical verification of the repaired candidate is pending.

Build evidence: source commit `4c7de41d73992bd1d723b0d91df3e0e299a2b969`, Apple run [41718510362](https://github.com/hihi9999yty-oss/saomd-ios-build/actions/runs/41718510362), all 104 native test groups passed including 13 dedicated board-callback assertions. Actual compiled hook reader and trampoline checks passed 144 cases each. Test52 build 60957 is 16,662,267 bytes with SHA256 `ee79e0efb8403a3f77328b675c5637ccabf2685c5c7fd935994c39153c198662`. The exact same graft executable, app bundle and resource configuration are retained from Test51. No backend, account, formation, or resource-cache changes were made.

Device check: install over the existing app with the same iloader identity, open Upgrade > Unlock Attributes and select an owned character. The board must open without the old connection error; then try one eligible node only if its listed level, parents and materials are satisfied. Confirm its status survives reopening. No device result has been claimed for Test52 yet.
