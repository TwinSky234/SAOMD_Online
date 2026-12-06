# SAOMD_Revive 61115 Mac handoff

[Conversation archive and Mac continuation notes](handoff/saomd-conversation/README.md)

This branch captures the current iOS client and backend source based on f8256a9dd6b5afa17a2e664155bc55889b42b84f. The Underworld episode **Echoes at the Ferry** is included. The release compiler snapshot in the Mac source ZIP records the precise native files used for build 61115.

## Build 61115 on a Mac

Download the three archives from the private Drive release folder. The ready-made unsigned IPA is also there. [Build 61115 on Google Drive](https://drive.google.com/drive/folders/1W6vIwKNWcbsFmBSWstZFKWQtopDOGD1N)

| Archive | SHA-256 |
| --- | --- |
| SAOMD_Revive-61115-Mac-source.zip | 754c2d6b3151184f5d65536c69b2336c04b39cd6b5f779e5051e70080c4a3375 |
| SAOMD_Revive-61115-build-inputs.zip | 171dd59a74f686ed7b92115c49f8d85599dfee57977a3f31aaa7ffafc9d775b3 |
| SAOMD_Revive-61115-offline-Mac-dependencies.zip | f603a7060dd3cb0170f9d90e7404ed7031f06a181d8024edf336093f1b8295aa |

Extract the source and build-inputs ZIPs into the same directory so their top-level SAOMD_Revive-61115 folders merge. Extract the offline dependency ZIP beside it and follow START-HERE-OFFLINE.md. The Mac needs Xcode's iPhoneOS SDK and standard CPython 3.11 through 3.14. From the extracted dependency folder, run the following with the actual path to the merged folder.

    bash build-offline.sh "/full/path/to/SAOMD_Revive-61115"

The script compiles the archived 61115 source in a scratch directory and runs IPA verification. The checked-in offline build scripts and dependency lock under ios/build-support/61115-offline are also available here for review. The Drive dependency ZIP supplies the Frida archive and Python wheels.

For development on the current branch, run bash ios/build-bridge.sh from the repository root on the Mac. This compiles the current source. Use the archived compiler snapshot above when rebuilding the released 61115 baseline.

Packaging from the handoff with the supplied release bridge reproduced all 398 embedded IPA entries. The native Mac build and on-device test are separate verification steps.
