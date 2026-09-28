# R4.1 correlated list path: instruction-backed assessment

## Inputs and user confirmation

Runtime evidence: SAOMD-R41-Scenes-20260929-073244.log (150 bins,18 calls, normal finish). User confirms repeated navigation and no visible closure/unresponsiveness. Static input: SAOMD-v05b-Focused-UI-Builders-R2.txt, original ELF SHA71926f0e8e7428e5782eddc641cfc1591e61861d66983cc8b742b1d9aa0b6952. Read focused sites05–07 and copy helper body. Static disassembly is user-provided analysis; source labels saying semantics unproven are not function-name evidence.

## Observed instructions

| Site | Instruction-backed behavior | Interpretation / limit |
|---|---|---|
|0x11AA35C|Accessor result consumed by LDP x21,x22,[x0] at0x11AA360. At0x11AA3E8–3F0 computes (end-begin)>>3; passes its address to0xB2AAA4 and resulting temporary to0x16CA0F4.|Consistent with formatting/displaying entry count; no list transformation established here. Widget identity still unconfirmed.|
|0x11AC684|Routine prologue at0x11AC65C; accessor result becomes x1, SP becomes x0; BL0xCB060C at0x11AC690.|Copies source vector into stack-local vector header.|
|0xCB060C|Zeros destination header; computes (end-begin)>>3; allocates through0x97AEB0; stores capacity end; loops loading and storing eight-byte entries; increments end.|Separate entry-storage allocation with shallow copy. Does not clone pointed-to character objects. Generic helper is used elsewhere and is not safe as a global filter target.|
|0x11AC6B4–6C8|Calls0xFA14BC then0xFA6208 with x0=SP,w1=1.|Transformations are unknown here; do not label them sorting/filtering without their bodies.|
|0x11AC6CC–6DC|Loads vtable from x19, loads slot+0x760; x0=x19,x1=SP; BLR x8.|Local vector handoff to virtual method. Runtime target, class identity and ownership/retention behavior unverified.|
|0x11AC6E0–710|Loads local begin/end, adjusts end and frees local entry storage via0x97BF60. Normal return0x11AC728; exception cleanup follows.|Temporary vector storage is cleaned up after handoff. Receiver cannot be assumed to retain its backing buffer; must inspect receiver. Shared pointees remain a separate lifetime concern.|
|0x11B4C40|Loads source begin/end, calculates count at0x11B4CCC–CD4 and formats/passes it through0xB2AAA4/0x16C8904.|Another count-display candidate, correlated with broader navigation but not a verified row list builder.|

The paired callsites are not two interchangeable roster-building hooks. Current evidence prioritizes the local vector pipeline in0x11AC65C for further investigation, while0x11AA35C likely covers count display.

## Next diagnostic design boundary

First inspect0xFA14BC,0xFA6208 and class/vtable references around0x11AC65C. Their bodies/actual virtual target are not supplied by the windows read here. If runtime inspection is required, scope it to this exact guarded routine and compare bounded local vector header/count observations after copy, after each helper, and immediately before handoff. A new runtime observer must be built/tested separately; no such observer is delivered by this document. Readability/alignment/length bounds and safe failure are required for any future memory reads. Use module-relative target classification rather than raw pointer logs.

Do not infer ownership by list count, do not invoke protected getters to guess IDs, and do not splice/free the global952 vector or edit its shared character objects. A future owned-only UI projection must preserve correct identity, dynamic backend-owned N, lifetimes, selection behavior and count consistency. The backend default starter does not justify permanently forcing Kirito.

## Growthbeat exception disposition

Record as a real startup exception with unknown underlying cause. Same-PID observer completion plus user-observed responsiveness establishes that the game remained usable in this capture. It does not establish the exception is harmless in every situation or that the SDK request succeeded. No network-policy or exception-handler changes warranted solely by this trace.
