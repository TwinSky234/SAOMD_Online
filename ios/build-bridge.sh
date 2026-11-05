#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p artifacts/ios-bridge vendor/ios-gum
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/StartupTutorialGateTests.cpp -o artifacts/ios-bridge/startup-tutorial-gate-tests
artifacts/ios-bridge/startup-tutorial-gate-tests | tee artifacts/ios-bridge/startup-tutorial-gate-tests.txt
curl --fail --location --silent --show-error \
  https://github.com/frida/frida/releases/download/17.24.3/frida-gum-devkit-17.24.3-ios-arm64.tar.xz \
  -o vendor/ios-gum/devkit.tar.xz
echo '5d1b4c9aad03a059e6154bbc773a612e5baff3f868e9263be6dd2af1b6761115  vendor/ios-gum/devkit.tar.xz' | shasum -a 256 -c -
tar -xJf vendor/ios-gum/devkit.tar.xz -C vendor/ios-gum
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -DGUM_STATIC -Ivendor/ios-gum -fsyntax-only ios/native/GameplayRuntime.mm ios/native/SkillRuntime.mm
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOScoutArt.m ios/backend/SAOScoutArtDownload.m ios/tests/ScoutArtDownloadTests.m -framework Foundation -o artifacts/ios-bridge/scout-art-download-tests
artifacts/ios-bridge/scout-art-download-tests | tee artifacts/ios-bridge/scout-art-download-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/tests/ScoutArtworkPlanTests.mm -framework Foundation -o artifacts/ios-bridge/scout-artwork-plan-tests
artifacts/ios-bridge/scout-artwork-plan-tests | tee artifacts/ios-bridge/scout-artwork-plan-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/TownPromoData.mm ios/native/ScoutCatalog.mm ios/tests/TownPromoTests.mm -framework Foundation -o artifacts/ios-bridge/town-promo-tests
artifacts/ios-bridge/town-promo-tests | tee artifacts/ios-bridge/town-promo-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/TownBannerSnapshotTests.cpp -o artifacts/ios-bridge/town-banner-snapshot-tests
artifacts/ios-bridge/town-banner-snapshot-tests | tee artifacts/ios-bridge/town-banner-snapshot-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/WeaponScoutStateTests.cpp -o artifacts/ios-bridge/weapon-scout-state-tests
artifacts/ios-bridge/weapon-scout-state-tests | tee artifacts/ios-bridge/weapon-scout-state-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOWeaponScoutJournal.mm ios/tests/WeaponScoutJournalTests.mm -framework Foundation -o artifacts/ios-bridge/weapon-scout-journal-tests
artifacts/ios-bridge/weapon-scout-journal-tests | tee artifacts/ios-bridge/weapon-scout-journal-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOWeaponScoutJournal.mm ios/native/WeaponScoutDrawData.mm ios/tests/WeaponScoutDrawDataTests.mm -framework Foundation -o artifacts/ios-bridge/weapon-scout-draw-data-tests
artifacts/ios-bridge/weapon-scout-draw-data-tests | tee artifacts/ios-bridge/weapon-scout-draw-data-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOWeaponScoutJournal.mm ios/native/WeaponScoutWitness.mm ios/tests/WeaponScoutWitnessTests.mm -framework Foundation -o artifacts/ios-bridge/weapon-scout-witness-tests
artifacts/ios-bridge/weapon-scout-witness-tests | tee artifacts/ios-bridge/weapon-scout-witness-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/WeaponScoutCatalog.mm ios/tests/WeaponScoutCatalogTests.mm -framework Foundation -o artifacts/ios-bridge/weapon-scout-catalog-tests
artifacts/ios-bridge/weapon-scout-catalog-tests | tee artifacts/ios-bridge/weapon-scout-catalog-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOScoutArt.m ios/tests/ScoutArtPathTests.m -framework Foundation -o artifacts/ios-bridge/scout-art-path-tests
artifacts/ios-bridge/scout-art-path-tests | tee artifacts/ios-bridge/scout-art-path-tests.txt
xcrun clang -fobjc-arc -O2 ios/tests/PublicNoticePolicyTests.m -framework Foundation -o artifacts/ios-bridge/public-notice-policy-tests
artifacts/ios-bridge/public-notice-policy-tests | tee artifacts/ios-bridge/public-notice-policy-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/OwnedFooterUITests.cpp -o artifacts/ios-bridge/owned-footer-ui-tests
artifacts/ios-bridge/owned-footer-ui-tests | tee artifacts/ios-bridge/owned-footer-ui-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O1 -fsanitize=address,undefined ios/tests/OwnedMenuCapacityTests.mm -framework Foundation -o artifacts/ios-bridge/owned-menu-capacity-tests
artifacts/ios-bridge/owned-menu-capacity-tests | tee artifacts/ios-bridge/owned-menu-capacity-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O1 -fsanitize=address,undefined -fsanitize-address-use-after-return=always ios/tests/RetainedContextProofTests.mm -framework Foundation -o artifacts/ios-bridge/retained-context-proof-tests
ASAN_OPTIONS=detect_stack_use_after_return=1 artifacts/ios-bridge/retained-context-proof-tests | tee artifacts/ios-bridge/retained-context-proof-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOExternalAssets.m ios/tests/ExternalAssetsTests.m -framework Foundation -o artifacts/ios-bridge/external-assets-tests
artifacts/ios-bridge/external-assets-tests | tee artifacts/ios-bridge/external-assets-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOStartupSaveInspection.m ios/tests/StartupSaveInspectionTests.m -framework Foundation -o artifacts/ios-bridge/startup-save-inspection-tests
artifacts/ios-bridge/startup-save-inspection-tests | tee artifacts/ios-bridge/startup-save-inspection-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/OwnedProfileRefreshTests.cpp -o artifacts/ios-bridge/owned-profile-refresh-tests
artifacts/ios-bridge/owned-profile-refresh-tests | tee artifacts/ios-bridge/owned-profile-refresh-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/StartupProfileViewTests.cpp -o artifacts/ios-bridge/startup-profile-view-tests
artifacts/ios-bridge/startup-profile-view-tests | tee artifacts/ios-bridge/startup-profile-view-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/ProfileNetworkActivationTests.cpp -o artifacts/ios-bridge/profile-network-activation-tests
artifacts/ios-bridge/profile-network-activation-tests | tee artifacts/ios-bridge/profile-network-activation-tests.txt
# Native contract tests use synthetic injected credentials/HTTP only, never a
# real backend or the runner's Keychain. No device IPA is generated by this job.
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -c ios/native/ScoutDrawData.mm -o vendor/ios-gum/host-scout-data.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOScoutJournal.mm -o vendor/ios-gum/host-scout-journal.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOWeaponScoutJournal.mm -o vendor/ios-gum/host-weapon-scout-journal.o
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/BackendTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/backend-tests
artifacts/ios-bridge/backend-tests | tee artifacts/ios-bridge/backend-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/CoopTransportTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/coop-transport-tests
artifacts/ios-bridge/coop-transport-tests | tee artifacts/ios-bridge/coop-transport-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/FreeCheckoutTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/free-checkout-tests
artifacts/ios-bridge/free-checkout-tests | tee artifacts/ios-bridge/free-checkout-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/StoryObjectivesTransportTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/story-objectives-transport-tests
artifacts/ios-bridge/story-objectives-transport-tests | tee artifacts/ios-bridge/story-objectives-transport-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/WalletRefreshEpochTests.cpp -o artifacts/ios-bridge/wallet-refresh-epoch-tests
artifacts/ios-bridge/wallet-refresh-epoch-tests | tee artifacts/ios-bridge/wallet-refresh-epoch-tests.txt
for name in QuestCompletionProof QuestProgressProjection QuestObjectiveEvidence; do
  xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined "ios/tests/${name}Tests.cpp" -o "artifacts/ios-bridge/${name}-tests"
  "artifacts/ios-bridge/${name}-tests" | tee "artifacts/ios-bridge/${name}-tests.txt"
done
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOQuestClearQueue.m ios/backend/SAORequestContract.m ios/tests/QuestClearQueueTests.m -framework Foundation -o artifacts/ios-bridge/quest-clear-queue-tests
artifacts/ios-bridge/quest-clear-queue-tests | tee artifacts/ios-bridge/quest-clear-queue-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/backend/SAOStartupLedger.m ios/tests/StartupNameTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/startup-name-tests
artifacts/ios-bridge/startup-name-tests | tee artifacts/ios-bridge/startup-name-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/backend/SAOStartupLedger.m ios/tests/FreshRegistrationTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/fresh-registration-tests
artifacts/ios-bridge/fresh-registration-tests | tee artifacts/ios-bridge/fresh-registration-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/ScoutRecoveryTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/scout-recovery-tests
artifacts/ios-bridge/scout-recovery-tests | tee artifacts/ios-bridge/scout-recovery-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/tests/WeaponScoutTransportTests.m \
  vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/weapon-scout-transport-tests
artifacts/ios-bridge/weapon-scout-transport-tests | tee artifacts/ios-bridge/weapon-scout-transport-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/native/WeaponScoutCoordinator.mm -o vendor/ios-gum/host-weapon-coordinator.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/tests/WeaponScoutCoordinatorTests.mm -o vendor/ios-gum/host-weapon-coordinator-tests.o
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m vendor/ios-gum/host-weapon-coordinator.o vendor/ios-gum/host-weapon-coordinator-tests.o vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/weapon-scout-coordinator-tests
artifacts/ios-bridge/weapon-scout-coordinator-tests | tee artifacts/ios-bridge/weapon-scout-coordinator-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/native/WeaponScoutWitness.mm -o vendor/ios-gum/host-weapon-witness.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/native/WeaponScoutStartupCoordinator.mm -o vendor/ios-gum/host-weapon-startup.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/tests/WeaponScoutStartupTests.mm -o vendor/ios-gum/host-weapon-startup-tests.o
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m vendor/ios-gum/host-weapon-witness.o vendor/ios-gum/host-weapon-startup.o vendor/ios-gum/host-weapon-startup-tests.o vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/weapon-scout-startup-tests
artifacts/ios-bridge/weapon-scout-startup-tests | tee artifacts/ios-bridge/weapon-scout-startup-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/ScoutDrawData.mm ios/native/ScoutNativeCoordinator.mm ios/backend/SAOScoutNativeJournal.mm ios/tests/ScoutNativeRecoveryTests.mm \
  -framework Foundation -o artifacts/ios-bridge/scout-native-recovery-tests
artifacts/ios-bridge/scout-native-recovery-tests | tee artifacts/ios-bridge/scout-native-recovery-tests.txt
for source in SAOBackendClient SAORequestContract SAOCoopContract; do
  xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c "ios/backend/$source.m" -o "vendor/ios-gum/host-action-$source.o"
done
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum \
  -c ios/native/PhotonRuntime.mm -o vendor/ios-gum/PhotonRuntime.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum \
  -c ios/native/StartupRuntime.mm -o vendor/ios-gum/StartupRuntime.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 ios/tests/RequestContractLinkageTests.mm vendor/ios-gum/host-action-SAORequestContract.o -fsanitize=address,undefined -framework Foundation -o artifacts/ios-bridge/request-contract-linkage-tests
artifacts/ios-bridge/request-contract-linkage-tests | tee artifacts/ios-bridge/request-contract-linkage-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined \
  vendor/ios-gum/host-action-SAOBackendClient.o vendor/ios-gum/host-action-SAORequestContract.o vendor/ios-gum/host-action-SAOCoopContract.o \
  ios/backend/SAOScoutJournal.mm ios/backend/SAOWeaponScoutJournal.mm ios/backend/SAOScoutNativeJournal.mm ios/native/ScoutDrawData.mm ios/native/ScoutNativeCoordinator.mm ios/tests/ScoutActionTests.mm \
  -framework Foundation -framework Security -o artifacts/ios-bridge/scout-action-tests
artifacts/ios-bridge/scout-action-tests | tee artifacts/ios-bridge/scout-action-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/backend/SAOStartupLedger.m -o vendor/ios-gum/host-tutorial-ledger.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined \
  vendor/ios-gum/host-action-SAOBackendClient.o vendor/ios-gum/host-action-SAORequestContract.o vendor/ios-gum/host-action-SAOCoopContract.o \
  vendor/ios-gum/host-tutorial-ledger.o ios/backend/SAOScoutJournal.mm ios/backend/SAOWeaponScoutJournal.mm ios/backend/SAOScoutNativeJournal.mm \
  ios/native/ScoutDrawData.mm ios/native/ScoutNativeCoordinator.mm ios/native/TutorialScoutCoordinator.mm ios/tests/TutorialScoutRecoveryTests.mm \
  -framework Foundation -framework Security -o artifacts/ios-bridge/tutorial-scout-recovery-tests
artifacts/ios-bridge/tutorial-scout-recovery-tests | tee artifacts/ios-bridge/tutorial-scout-recovery-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAORequestContract.m ios/tests/RequestContractTests.m \
  -framework Foundation -o artifacts/ios-bridge/request-contract-tests
artifacts/ios-bridge/request-contract-tests | tee artifacts/ios-bridge/request-contract-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/NativeCallbackTests.cpp \
  -o artifacts/ios-bridge/native-callback-tests
artifacts/ios-bridge/native-callback-tests | tee artifacts/ios-bridge/native-callback-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/StartupProfileDeliveryTests.cpp -o artifacts/ios-bridge/startup-profile-tests
artifacts/ios-bridge/startup-profile-tests | tee artifacts/ios-bridge/startup-profile-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/StartupProfileImportTests.cpp -o artifacts/ios-bridge/startup-profile-import-tests
artifacts/ios-bridge/startup-profile-import-tests | tee artifacts/ios-bridge/startup-profile-import-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/StartupProfileDisposalTests.cpp -o artifacts/ios-bridge/startup-profile-disposal-tests
artifacts/ios-bridge/startup-profile-disposal-tests | tee artifacts/ios-bridge/startup-profile-disposal-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/StartupProfileActivationTests.cpp -o artifacts/ios-bridge/startup-profile-activation-tests
artifacts/ios-bridge/startup-profile-activation-tests | tee artifacts/ios-bridge/startup-profile-activation-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopSessionDestructionTests.cpp -o artifacts/ios-bridge/coop-session-destruction-tests
artifacts/ios-bridge/coop-session-destruction-tests | tee artifacts/ios-bridge/coop-session-destruction-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/MissionDeliveryTests.cpp \
  -o artifacts/ios-bridge/mission-delivery-tests
artifacts/ios-bridge/mission-delivery-tests | tee artifacts/ios-bridge/mission-delivery-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/GiftDeliveryTests.cpp \
  -o artifacts/ios-bridge/gift-delivery-tests
artifacts/ios-bridge/gift-delivery-tests | tee artifacts/ios-bridge/gift-delivery-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeValueTests.cpp \
  -o artifacts/ios-bridge/native-value-tests
artifacts/ios-bridge/native-value-tests | tee artifacts/ios-bridge/native-value-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/NativeJSON.mm ios/tests/NativeJSONTests.mm \
  -framework Foundation -o artifacts/ios-bridge/native-json-tests
artifacts/ios-bridge/native-json-tests | tee artifacts/ios-bridge/native-json-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/AbilityBoardDeliveryTests.cpp -o artifacts/ios-bridge/ability-board-delivery-tests
artifacts/ios-bridge/ability-board-delivery-tests | tee artifacts/ios-bridge/ability-board-delivery-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/ClaimDeliveryTests.cpp \
  -o artifacts/ios-bridge/claim-delivery-tests
artifacts/ios-bridge/claim-delivery-tests | tee artifacts/ios-bridge/claim-delivery-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOClaimNativeJournal.mm ios/native/ClaimData.mm ios/tests/ClaimNativeJournalTests.mm -framework Foundation -o artifacts/ios-bridge/claim-native-journal-tests
artifacts/ios-bridge/claim-native-journal-tests | tee artifacts/ios-bridge/claim-native-journal-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/ClaimData.mm ios/native/NativeJSON.mm ios/tests/ClaimDataTests.mm \
  -framework Foundation -o artifacts/ios-bridge/claim-data-tests
artifacts/ios-bridge/claim-data-tests | tee artifacts/ios-bridge/claim-data-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -fno-sanitize=function ios/native/ScoutCatalog.mm ios/tests/ScoutTests.mm \
  -framework Foundation -o artifacts/ios-bridge/scout-tests
artifacts/ios-bridge/scout-tests | tee artifacts/ios-bridge/scout-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -fno-sanitize=function ios/native/ScoutDrawData.mm ios/tests/ScoutDrawTests.mm \
  -framework Foundation -o artifacts/ios-bridge/scout-draw-tests
artifacts/ios-bridge/scout-draw-tests | tee artifacts/ios-bridge/scout-draw-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/ScoutRosterTests.cpp -o artifacts/ios-bridge/scout-roster-tests
artifacts/ios-bridge/scout-roster-tests | tee artifacts/ios-bridge/scout-roster-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/ScoutStableIDTests.cpp -o artifacts/ios-bridge/scout-stable-id-tests
artifacts/ios-bridge/scout-stable-id-tests | tee artifacts/ios-bridge/scout-stable-id-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeTitleTests.cpp -o artifacts/ios-bridge/native-title-tests
artifacts/ios-bridge/native-title-tests | tee artifacts/ios-bridge/native-title-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonRoomPropertyTests.cpp -o artifacts/ios-bridge/photon-room-property-tests
artifacts/ios-bridge/photon-room-property-tests | tee artifacts/ios-bridge/photon-room-property-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopRoomNameTests.cpp -o artifacts/ios-bridge/coop-room-name-tests
artifacts/ios-bridge/coop-room-name-tests | tee artifacts/ios-bridge/coop-room-name-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonTownSnapshotTests.cpp -o artifacts/ios-bridge/photon-town-snapshot-tests
artifacts/ios-bridge/photon-town-snapshot-tests | tee artifacts/ios-bridge/photon-town-snapshot-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonPeerTeamTests.cpp -o artifacts/ios-bridge/photon-peer-team-tests
artifacts/ios-bridge/photon-peer-team-tests | tee artifacts/ios-bridge/photon-peer-team-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopPeerProfilePayloadTests.cpp -o artifacts/ios-bridge/coop-peer-profile-payload-tests
artifacts/ios-bridge/coop-peer-profile-payload-tests | tee artifacts/ios-bridge/coop-peer-profile-payload-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonPeerRequestTests.cpp -o artifacts/ios-bridge/photon-peer-request-tests
artifacts/ios-bridge/photon-peer-request-tests | tee artifacts/ios-bridge/photon-peer-request-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopPeerProfileDeliveryTests.cpp -o artifacts/ios-bridge/coop-peer-profile-delivery-tests
artifacts/ios-bridge/coop-peer-profile-delivery-tests | tee artifacts/ios-bridge/coop-peer-profile-delivery-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopDepartureTests.cpp -o artifacts/ios-bridge/coop-departure-tests
artifacts/ios-bridge/coop-departure-tests | tee artifacts/ios-bridge/coop-departure-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopUpdateDeliveryTests.cpp -o artifacts/ios-bridge/coop-update-delivery-tests
artifacts/ios-bridge/coop-update-delivery-tests | tee artifacts/ios-bridge/coop-update-delivery-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopReturnTests.cpp -o artifacts/ios-bridge/coop-return-tests
artifacts/ios-bridge/coop-return-tests | tee artifacts/ios-bridge/coop-return-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeQuestProgressTests.cpp -o artifacts/ios-bridge/native-quest-progress-tests
artifacts/ios-bridge/native-quest-progress-tests | tee artifacts/ios-bridge/native-quest-progress-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeTutorialProgressTests.cpp -o artifacts/ios-bridge/native-tutorial-progress-tests
artifacts/ios-bridge/native-tutorial-progress-tests | tee artifacts/ios-bridge/native-tutorial-progress-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeFormationTests.cpp -o artifacts/ios-bridge/native-formation-tests
artifacts/ios-bridge/native-formation-tests | tee artifacts/ios-bridge/native-formation-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/NativeFormationData.mm ios/tests/NativeFormationDataTests.mm -framework Foundation -o artifacts/ios-bridge/native-formation-data-tests
artifacts/ios-bridge/native-formation-data-tests | tee artifacts/ios-bridge/native-formation-data-tests.txt
xcrun clang++ -x objective-c++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOExistingSaveArchive.m ios/backend/SAOExistingOwnedSaveValidation.m ios/native/NativeFormationData.mm ios/native/NativeEquipmentData.mm ios/native/NativeUserInfoData.mm ios/native/NativeOwnedSaveData.mm ios/tests/ExistingSaveArchiveTests.mm -framework Foundation -o artifacts/ios-bridge/existing-save-archive-tests
artifacts/ios-bridge/existing-save-archive-tests | tee artifacts/ios-bridge/existing-save-archive-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeEquipmentTests.cpp -o artifacts/ios-bridge/native-equipment-tests
artifacts/ios-bridge/native-equipment-tests | tee artifacts/ios-bridge/native-equipment-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeUserInfoTests.cpp -o artifacts/ios-bridge/native-user-info-tests
artifacts/ios-bridge/native-user-info-tests | tee artifacts/ios-bridge/native-user-info-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/NativeCharacterSaveTests.cpp -o artifacts/ios-bridge/native-character-save-tests
artifacts/ios-bridge/native-character-save-tests | tee artifacts/ios-bridge/native-character-save-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/NativeOwnedSaveData.mm ios/native/NativeFormationData.mm ios/tests/NativeOwnedSaveDataTests.mm -framework Foundation -o artifacts/ios-bridge/native-owned-save-data-tests
artifacts/ios-bridge/native-owned-save-data-tests | tee artifacts/ios-bridge/native-owned-save-data-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CharacterHydrationStateTests.cpp -o artifacts/ios-bridge/character-hydration-state-tests
artifacts/ios-bridge/character-hydration-state-tests | tee artifacts/ios-bridge/character-hydration-state-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/DownloadScreenTests.cpp -o artifacts/ios-bridge/download-screen-tests
artifacts/ios-bridge/download-screen-tests | tee artifacts/ios-bridge/download-screen-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/NameDeliveryTests.cpp -o artifacts/ios-bridge/name-delivery-tests
artifacts/ios-bridge/name-delivery-tests | tee artifacts/ios-bridge/name-delivery-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOStartupLedger.m ios/tests/StartupLedgerTests.m -framework Foundation -o artifacts/ios-bridge/startup-tests
artifacts/ios-bridge/startup-tests | tee artifacts/ios-bridge/startup-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOTutorialState.m ios/tests/TutorialStateTests.m -framework Foundation -o artifacts/ios-bridge/tutorial-state-tests
artifacts/ios-bridge/tutorial-state-tests | tee artifacts/ios-bridge/tutorial-state-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOStartupLedger.m ios/backend/SAOStartupResources.m ios/tests/StartupResourcesTests.m -framework Foundation -o artifacts/ios-bridge/startup-resource-tests
artifacts/ios-bridge/startup-resource-tests | tee artifacts/ios-bridge/startup-resource-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOStartupLedger.m ios/backend/SAOStartupFileMap.m ios/tests/StartupFileMapTests.m -framework Foundation -o artifacts/ios-bridge/startup-file-tests
artifacts/ios-bridge/startup-file-tests | tee artifacts/ios-bridge/startup-file-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/StartupCompletionTests.cpp -o artifacts/ios-bridge/startup-completion-tests
artifacts/ios-bridge/startup-completion-tests | tee artifacts/ios-bridge/startup-completion-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 ios/backend/SAOCoopContract.m ios/tests/CoopContractTests.m -framework Foundation -o artifacts/ios-bridge/coop-contract-tests
artifacts/ios-bridge/coop-contract-tests | tee artifacts/ios-bridge/coop-contract-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopSessionTests.cpp -o artifacts/ios-bridge/coop-session-tests
artifacts/ios-bridge/coop-session-tests | tee artifacts/ios-bridge/coop-session-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/CoopControllerTests.cpp -o artifacts/ios-bridge/coop-controller-tests
artifacts/ios-bridge/coop-controller-tests | tee artifacts/ios-bridge/coop-controller-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/CoopSearchDeliveryTests.cpp -o artifacts/ios-bridge/coop-search-tests
artifacts/ios-bridge/coop-search-tests | tee artifacts/ios-bridge/coop-search-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/CoopJoinDeliveryTests.cpp -o artifacts/ios-bridge/coop-join-tests
artifacts/ios-bridge/coop-join-tests | tee artifacts/ios-bridge/coop-join-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined -fno-sanitize=function ios/tests/CoopPartyDeliveryTests.cpp -o artifacts/ios-bridge/coop-party-tests
artifacts/ios-bridge/coop-party-tests | tee artifacts/ios-bridge/coop-party-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonRouteTests.cpp -o artifacts/ios-bridge/photon-route-tests
artifacts/ios-bridge/photon-route-tests | tee artifacts/ios-bridge/photon-route-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonPacketIdentityTests.cpp -o artifacts/ios-bridge/photon-packet-tests
artifacts/ios-bridge/photon-packet-tests | tee artifacts/ios-bridge/photon-packet-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonActorIdentityTests.cpp -o artifacts/ios-bridge/photon-actor-tests
artifacts/ios-bridge/photon-actor-tests | tee artifacts/ios-bridge/photon-actor-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/PhotonOwnership.mm ios/native/ScoutDrawData.mm ios/tests/PhotonOwnershipTests.mm -framework Foundation -o artifacts/ios-bridge/photon-ownership-tests
artifacts/ios-bridge/photon-ownership-tests | tee artifacts/ios-bridge/photon-ownership-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/backend/SAOCoopContract.m -o vendor/ios-gum/host-startup-coop-contract.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/StartupOwnedBinding.mm ios/native/PhotonOwnership.mm ios/native/ScoutDrawData.mm vendor/ios-gum/host-startup-coop-contract.o ios/tests/StartupOwnedBindingTests.mm -framework Foundation -o artifacts/ios-bridge/startup-owned-binding-tests
artifacts/ios-bridge/startup-owned-binding-tests | tee artifacts/ios-bridge/startup-owned-binding-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/PhotonOwnership.mm ios/native/ScoutDrawData.mm vendor/ios-gum/host-startup-coop-contract.o ios/tests/OwnedProfileAcceptanceTests.mm -framework Foundation -o artifacts/ios-bridge/owned-profile-acceptance-tests
artifacts/ios-bridge/owned-profile-acceptance-tests | tee artifacts/ios-bridge/owned-profile-acceptance-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/FreshOwnedProfileData.mm ios/native/ScoutDrawData.mm ios/backend/SAOFreshOwnedImportJournal.mm vendor/ios-gum/host-startup-coop-contract.o ios/tests/FreshOwnedProfileTests.mm -framework Foundation -o artifacts/ios-bridge/fresh-owned-profile-tests
artifacts/ios-bridge/fresh-owned-profile-tests | tee artifacts/ios-bridge/fresh-owned-profile-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOProfileResumeCheckpoint.mm ios/native/ScoutDrawData.mm vendor/ios-gum/host-startup-coop-contract.o ios/tests/ProfileResumeTests.mm -framework Foundation -o artifacts/ios-bridge/profile-resume-tests
artifacts/ios-bridge/profile-resume-tests | tee artifacts/ios-bridge/profile-resume-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOProfileResumeCheckpoint.mm ios/native/PhotonOwnership.mm ios/native/ScoutDrawData.mm vendor/ios-gum/host-startup-coop-contract.o ios/tests/OwnedCheckpointDataTests.mm -framework Foundation -o artifacts/ios-bridge/owned-checkpoint-data-tests
artifacts/ios-bridge/owned-checkpoint-data-tests | tee artifacts/ios-bridge/owned-checkpoint-data-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m ios/backend/SAOStartupLedger.m ios/backend/SAOPrivateOnlineBootstrap.m ios/backend/SAOFreshProfileOwner.m ios/tests/PrivateOnlineBootstrapTests.m vendor/ios-gum/host-scout-data.o vendor/ios-gum/host-scout-journal.o vendor/ios-gum/host-weapon-scout-journal.o -lc++ -framework Foundation -framework Security -o artifacts/ios-bridge/private-online-bootstrap-tests
artifacts/ios-bridge/private-online-bootstrap-tests | tee artifacts/ios-bridge/private-online-bootstrap-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PrivateOnlineImageTests.cpp -o artifacts/ios-bridge/private-online-image-tests
artifacts/ios-bridge/private-online-image-tests | tee artifacts/ios-bridge/private-online-image-tests.txt
xcrun clang++ -std=c++17 -O2 -fsanitize=address,undefined ios/tests/PhotonMessageScopeTests.cpp -o artifacts/ios-bridge/photon-message-tests
artifacts/ios-bridge/photon-message-tests | tee artifacts/ios-bridge/photon-message-tests.txt
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined ios/native/GameplayData.mm ios/tests/GameplayDataTests.mm -framework Foundation -o artifacts/ios-bridge/gameplay-data-tests
artifacts/ios-bridge/gameplay-data-tests | tee artifacts/ios-bridge/gameplay-data-tests.txt
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/backend/SAOQuestRankJournal.m -o vendor/ios-gum/host-quest-rank-journal.o
xcrun clang -fobjc-arc -fblocks -O2 -fsanitize=address,undefined -c ios/backend/SAORequestContract.m -o vendor/ios-gum/host-rank-contract.o
xcrun clang++ -std=c++17 -fobjc-arc -fblocks -O2 -fsanitize=address,undefined vendor/ios-gum/host-quest-rank-journal.o vendor/ios-gum/host-rank-contract.o ios/tests/QuestRankTests.mm -framework Foundation -o artifacts/ios-bridge/quest-rank-tests
artifacts/ios-bridge/quest-rank-tests | tee artifacts/ios-bridge/quest-rank-tests.txt
xcrun clang++ -std=c++17 -O2 ios/tests/NativeValueSnapshot.cpp -o vendor/ios-gum/native-value-snapshot
vendor/ios-gum/native-value-snapshot > artifacts/ios-bridge/native-value-snapshot.json
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -O2 \
  -c ios/native/NativeCallback.cpp -o vendor/ios-gum/native-callback.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/native/MissionService.mm -o vendor/ios-gum/mission-service.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/native/GiftService.mm -o vendor/ios-gum/gift-service.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOClaimNativeJournal.mm -o vendor/ios-gum/claim-native-journal.o
for source in SkillRuntime GameplayRuntime GameplayData QuestRankRuntime TownPromoData TownPromoService PublicNoticePage FreeShopPage QuestProgressRuntime PhotonPrelude AccountMenuRuntime ExternalAssetRuntime ClaimService ClaimData NativeJSON NativeAppDefaults NativeProfileSnapshot OwnedProfileResumeService NativeFormationData NativeEquipmentData NativeUserInfoData NativeOwnedSaveData ExistingSaveService ScoutCatalog ScoutService ScoutDrawData WeaponScoutDrawData WeaponScoutWitness WeaponScoutCatalog WeaponScoutCoordinator WeaponScoutStartupCoordinator WeaponScoutService ScoutDrawService ScoutNativeCoordinator TutorialScoutCoordinator TutorialService StartupService StartupProfileService PrivateOnlineBootstrap FreshOwnedProfileService FreshOwnedProfileData StartupOwnedBinding NameService PhotonOwnership PhotonRouteService PhotonMessageService PhotonRoomPropertyService DownloadScreenService StartupFileService StartupCompletionService CoopJoinService CoopPartyService CoopSearchService; do
  xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum \
    -c "ios/native/$source.mm" -o "vendor/ios-gum/$source.o"
done
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/backend/SAOScoutJournal.mm -o vendor/ios-gum/scout-journal.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/backend/SAOWeaponScoutJournal.mm -o vendor/ios-gum/weapon-scout-journal.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/backend/SAOScoutNativeJournal.mm -o vendor/ios-gum/scout-native-journal.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOFreshOwnedImportJournal.mm -o vendor/ios-gum/fresh-owned-import-journal.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOProfileResumeCheckpoint.mm -o vendor/ios-gum/profile-resume-checkpoint.o
xcrun clang -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 \
  -dynamiclib -fobjc-arc -fblocks -O2 -DGUM_STATIC ios/backend/SAOStartupSaveInspection.m ios/backend/SAOExistingOwnedSaveValidation.m ios/backend/SAOExistingSaveArchive.m vendor/ios-gum/ExistingSaveService.o vendor/ios-gum/NativeEquipmentData.o vendor/ios-gum/NativeUserInfoData.o vendor/ios-gum/NativeOwnedSaveData.o \
  -Ivendor/ios-gum ios/bridge.m vendor/ios-gum/AccountMenuRuntime.o ios/backend/SAOExternalAssets.m ios/backend/SAOScoutArt.m ios/backend/SAOScoutArtDownload.m vendor/ios-gum/TownPromoData.o vendor/ios-gum/TownPromoService.o vendor/ios-gum/ExternalAssetRuntime.o ios/backend/SAOStartupLedger.m ios/backend/SAOPrivateOnlineBootstrap.m ios/backend/SAOFreshProfileOwner.m ios/backend/SAOTutorialState.m ios/backend/SAOStartupResources.m ios/backend/SAOStartupFileMap.m ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m vendor/ios-gum/native-callback.o vendor/ios-gum/mission-service.o vendor/ios-gum/gift-service.o vendor/ios-gum/ClaimService.o vendor/ios-gum/ClaimData.o vendor/ios-gum/NativeJSON.o vendor/ios-gum/NativeAppDefaults.o vendor/ios-gum/NativeProfileSnapshot.o vendor/ios-gum/OwnedProfileResumeService.o vendor/ios-gum/profile-resume-checkpoint.o vendor/ios-gum/ScoutCatalog.o vendor/ios-gum/ScoutService.o vendor/ios-gum/TutorialService.o vendor/ios-gum/libfrida-gum.a \
  vendor/ios-gum/PhotonOwnership.o vendor/ios-gum/StartupRuntime.o vendor/ios-gum/PhotonRuntime.o vendor/ios-gum/PhotonPrelude.o vendor/ios-gum/PublicNoticePage.o vendor/ios-gum/FreeShopPage.o vendor/ios-gum/QuestRankRuntime.o vendor/ios-gum/SkillRuntime.o vendor/ios-gum/GameplayRuntime.o vendor/ios-gum/GameplayData.o ios/backend/SAOQuestRankJournal.m vendor/ios-gum/QuestProgressRuntime.o ios/backend/SAOQuestClearQueue.m vendor/ios-gum/NativeFormationData.o vendor/ios-gum/ScoutDrawData.o vendor/ios-gum/WeaponScoutDrawData.o vendor/ios-gum/WeaponScoutWitness.o vendor/ios-gum/WeaponScoutCatalog.o vendor/ios-gum/WeaponScoutCoordinator.o vendor/ios-gum/WeaponScoutStartupCoordinator.o vendor/ios-gum/WeaponScoutService.o vendor/ios-gum/ScoutDrawService.o vendor/ios-gum/ScoutNativeCoordinator.o vendor/ios-gum/TutorialScoutCoordinator.o vendor/ios-gum/StartupService.o vendor/ios-gum/StartupProfileService.o vendor/ios-gum/PrivateOnlineBootstrap.o vendor/ios-gum/FreshOwnedProfileService.o vendor/ios-gum/FreshOwnedProfileData.o vendor/ios-gum/fresh-owned-import-journal.o vendor/ios-gum/StartupOwnedBinding.o vendor/ios-gum/NameService.o vendor/ios-gum/PhotonRouteService.o vendor/ios-gum/PhotonMessageService.o vendor/ios-gum/PhotonRoomPropertyService.o vendor/ios-gum/DownloadScreenService.o vendor/ios-gum/StartupFileService.o vendor/ios-gum/StartupCompletionService.o vendor/ios-gum/CoopJoinService.o vendor/ios-gum/CoopPartyService.o vendor/ios-gum/CoopSearchService.o vendor/ios-gum/scout-journal.o vendor/ios-gum/weapon-scout-journal.o vendor/ios-gum/scout-native-journal.o vendor/ios-gum/claim-native-journal.o -framework Foundation -framework UIKit -framework SafariServices -framework WebKit -framework Security -lc++ -lresolv -ldl -lm -liconv -lpthread \
  -Wl,-install_name,@executable_path/Frameworks/SaomdBridge.dylib \
  -o artifacts/ios-bridge/SaomdBridge.dylib
codesign --remove-signature artifacts/ios-bridge/SaomdBridge.dylib
otool -L artifacts/ios-bridge/SaomdBridge.dylib > artifacts/ios-bridge/dependencies.txt
python3 - <<'PY'
import hashlib,json,pathlib,re,struct
p=pathlib.Path('artifacts/ios-bridge/SaomdBridge.dylib'); data=p.read_bytes()
assert struct.unpack_from('<II',data)==(0xfeedfacf,0x100000c)
report={'mode':'diagnostic-only','frida_version':'17.24.3','sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'hook_offsets':['0x32a320','0x140858'],'on_device_verified':False,'online_features_enabled':False,'network_access':False,'save_writes':False}
hooks=re.findall(r'@"(0x[0-9a-f]+)"',pathlib.Path('ios/backend/SAOPrivateOnlineBootstrap.m').read_text())
assert len(hooks)==len(set(hooks))==72
report['private_online_bootstrap']={'capability_version':1,'required_bundle_identifier':'org.saomd.revival.private','accepted_private_bundle_identifiers':['org.saomd.revival.private','org.saomd.revival.private.signfix1','org.saomd.revival.private.startup3'],'iloader_team_suffix_supported':True,'required_hook_offsets':hooks,'info_fragment_sha256':hashlib.sha256(pathlib.Path('ios/PrivateOnlineInfo.plist').read_bytes()).hexdigest(),'diagnostic_bundle_enabled':False,'private_bundle_auto_enable':True,'explicit_info_opt_in_required':False,'info_override_supported':True,'startup_activation':'before-native-startup','photon_activation':'after-verified-native-owned-profile','registration_trigger':'native-profile-action','full_same_owner_resume':False,'same_owner_roster_checkpoint':True,'retained_native_profile_refresh':True,'physical_resume_verified':False,'profile_success_independent_of_sdk':True,'multiplayer_install_diagnostics':True,'original_registration_marker':1}
p.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
PY
