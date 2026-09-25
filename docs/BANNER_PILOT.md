# Three archived banner pictures: visual pilot

This mode shows three distinct historical English pictures in the Scout list, with no backend token or draw submission. Artwork was retrieved from SAOMD Fanadata on 2026-09-25; attribution and SHA-256 values are in `catalog/banner_pilot/*.json`. These are archived 500x235 JPEG copies, not claimed byte-identical original pack files. All six associated character master IDs occur in the verified build-555 roster.

- Defiant June Bride: Eydis [Carefree Bride] 146029; Alice [Determined Bride] 186026. Picture advertises a six-star guarantee on step 5.
- Seeker of Arcana ~Blank Card~: Kirito [THE WORLD] 36015; Leafa [JUSTICE] 26059. Picture advertises 50% off the first eleven.
- Catnap on a Starry Night: Tiese [Sweet Romance] 26018; Yuuki [Midnight Dream] 46002. Picture advertises 50% off the first eleven.

The archive's associated-character lists are not verified full draw pools. Rates, off-banner entries, discounts and guarantees remain unimplemented. Draw requests and details are disabled in this mode. The native layout retains a 25-diamond single-button placeholder; it cannot charge. Do not interpret it as recovered pricing.

Extract `SAOMD-Banner-Pilot-v1.zip` over the existing helper directory. Run `tools/Install-BannerPreview.ps1 -Adb <Google adb.exe> -Serial 127.0.0.1:5575` to copy just three images to the test app's external-files directory. Then run the usual `tools/Connect-BridgeProbe.ps1` with `-BannerArtPreview` instead of `-LiveScout`. Open Scout and swipe through the banners. Send screenshots and the JSONL. No reinstall or backend token is needed; the Gadget token is still required. Keep the live journal unchanged.

The three pack manifests were unfolded and searched for the recorded historical image paths; none of the 608 distinct Scout-related banner paths were present. They include Scout UI components but not these historical advertisement images. Banner references alone are not evidence of installed artwork.

This preview needs device verification for external-file access, native image layout and swiping. Local tests confirm three-entry delivery and blocked draws. The live Scout mode remains separate and continues to use the working personal pool.

## v2 image-routing correction

The v1 device capture delivered all three entries but the screenshot showed no images. Static native analysis established that TopLotteryUI calls the ID-based resolver at `fbc710` (returns at `115d994` and `115e0c0`). `info.button_image_path` belongs to the price-button data and does not feed this resolver. The synthetic IDs therefore resolved to nonexistent generated paths.

The v2 update clears that button-art field and maps only the three pilot IDs at those two callers to the archived JPEGs. It first tests file accessibility through the app's FileUtils, then copies the path into the native-owned return string using the native copy assignment at `b0dcfc`. Other callers and IDs remain unchanged. The capture records file availability and routing success separately. Rendering still needs a new BlueStacks screenshot.

Extract `SAOMD-Banner-Pilot-v2-update.zip` over the existing v1 helper folder. It reuses the three pictures already uploaded; no APK reinstall is needed. Run the same `-BannerArtPreview` command with a new capture filename. If a file is unavailable, rerun the existing `Install-BannerPreview.ps1` and retain its output.
