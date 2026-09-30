# M8 R2 Scout boot-order correction

Evidence from the 2026-09-30 19:02 SGT Android boot capture showed the native owned/factory hook returning, followed immediately by `owned-java-bridge-arm-enter` and then `unavailable-k1-retained`. No M8 Scout installer event appeared. This proves R1 still invoked the optional owned Java verifier bridge before the outer loader called `SAOMDM8ScoutInstaller.arm()`.

R2 moves `SAOMDM8ScoutInstaller.arm()` immediately after `owned-native-arm-returned` and before `owned-java-bridge-arm-enter` / `addon.armBridge()`. The existing Scout installer's internal order remains native footer/menu hooks first, deferred Java gateway second. Thus a verifier-bridge failure can no longer prevent the Town Scout entry hooks from being attached.

The proven footer hook block in `client/scout_preview.js` is intentionally unchanged. K1 remains the byte-identical first-boot roster filter. Gateway authentication, backend catalogue access, ownership verification, and charged draws remain separate gates. Paid draws stay disabled for the preview.

Source fix: a6d87fcceda004ae90972a12adb3e6240d6339ef.
Regression test: 2193c584aacdb9f55e016e561a5889d018593818.
Windows-guarded R2 installer source: tools/m8/Install-SAOMD-M8-R2-Test.ps1.

R2 package produced from the installed R1 ARM64 candidate:
- required prior R1 ARM64 SHA256: `bbf67447648352b7328a904b2983efc91727f6d1f1778699f6a9c02ae484bb2b`
- R2 boot payload SHA256: `161bdf91a5da2bb099da8fd1a40e2d6cfce9e1042d0d4f1f13f7affd33bf7624`
- R2 signed ARM64 SHA256: `8d2d18fdd622b00160cd2521a4a72f01797f0079609df1a4b13e7e6e9d485187`
- signing certificate SHA256: `1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953`
- unchanged M8 BASE SHA256: `4eac352ff5922128a8ba80c9c1a4b5550903a894da5fb7615f0da7e54bf98987`

Local integrity checks passed, the original libcocos2dcpp entry remains 4096-byte aligned, and the signing certificate matches the existing test installation. Actual Android Scout unlock is still pending the user's R2 run on 127.0.0.1:5595.
