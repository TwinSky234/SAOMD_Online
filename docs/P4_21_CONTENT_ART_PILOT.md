# SAOMD P4.21 content-art pilot

This is a **content-only validation**, not the final updater.

It extracts only the two currently scheduled Scout images from the user's original Extracted ZIP archive(s), verifies the exact expected size and SHA-256, then copies them to the build555 external content path used by P4.20:

- 20023_scout_top.png
- 20091_scout_top_s.png

It does not install an APK, change Supabase, charge diamonds, change ownership, or touch the native save.

Purpose: prove that P4.20's scheduled banner image routing works once the original resource files exist. After this succeeds, the same verified files/paths will become the first payload for the automatic in-game content updater.

Run with SAOMD completely closed:

powershell -ExecutionPolicy Bypass -File .\Install-SAOMD-P4.21-Content-Art-Pilot.ps1

If the ZIP is not named Extracted.zip / Extracted2.zip / Extracted3.zip in Downloads, pass one or more paths:

powershell -ExecutionPolicy Bypass -File .\Install-SAOMD-P4.21-Content-Art-Pilot.ps1 -Archives "C:\path\Extracted.zip"
