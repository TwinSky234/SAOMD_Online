#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if (( $# > 1 )); then
  echo "Usage: $0 [--device-only]" >&2
  exit 2
fi
case "${1-}" in
  "") host_tests_passed=true ;;
  --device-only) host_tests_passed=false ;;
  *) echo "Usage: $0 [--device-only]" >&2; exit 2 ;;
esac
mkdir -p artifacts/ios-bridge vendor/ios-gum
curl --fail --location --silent --show-error \
  https://github.com/frida/frida/releases/download/17.24.3/frida-gum-devkit-17.24.3-ios-arm64.tar.xz \
  -o vendor/ios-gum/devkit.tar.xz
echo '5d1b4c9aad03a059e6154bbc773a612e5baff3f868e9263be6dd2af1b6761115  vendor/ios-gum/devkit.tar.xz' | shasum -a 256 -c -
tar -xJf vendor/ios-gum/devkit.tar.xz -C vendor/ios-gum
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -DGUM_STATIC -Ivendor/ios-gum -fsyntax-only ios/native/GameplayRuntime.mm ios/native/SkillRuntime.mm ios/native/AccountMenuRuntime.mm
if [[ "$host_tests_passed" == true ]]; then
  bash ios/run-bridge-host-tests.sh
fi
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum \
  -c ios/native/PhotonRuntime.mm -o vendor/ios-gum/PhotonRuntime.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum \
  -c ios/native/StartupRuntime.mm -o vendor/ios-gum/StartupRuntime.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -O2 \
  -c ios/native/NativeCallback.cpp -o vendor/ios-gum/native-callback.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/native/MissionService.mm -o vendor/ios-gum/mission-service.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 \
  -c ios/native/GiftService.mm -o vendor/ios-gum/gift-service.o
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -c ios/backend/SAOClaimNativeJournal.mm -o vendor/ios-gum/claim-native-journal.o
for source in SkillRuntime GameplayRuntime GameplayData QuestRankRuntime TownPromoData TownPromoService PublicNoticePage FreeShopPage QuestProgressRuntime PhotonPrelude AccountMenuRuntime ExternalAssetRuntime PvpRuntime ClaimService ClaimData NativeJSON NativeAppDefaults NativeProfileSnapshot OwnedProfileResumeService NativeFormationData NativeEquipmentData NativeUserInfoData NativeOwnedSaveData ExistingSaveService ScoutCatalog ScoutService ScoutDrawData WeaponScoutDrawData WeaponScoutWitness WeaponScoutCatalog WeaponScoutCoordinator WeaponScoutStartupCoordinator WeaponScoutService ScoutDrawService ScoutNativeCoordinator TutorialScoutCoordinator TutorialService StartupService StartupProfileService PrivateOnlineBootstrap FreshOwnedProfileService FreshOwnedProfileData StartupOwnedBinding NameService PhotonOwnership PhotonRouteService PhotonMessageService PhotonRoomPropertyService DownloadScreenService StartupFileService StartupCompletionService CoopJoinService CoopPartyService CoopSearchService; do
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
xcrun clang++ -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 -std=c++17 -fobjc-arc -fblocks -O2 -DGUM_STATIC -Ivendor/ios-gum -c ios/native/DeviceTransfer.mm -o vendor/ios-gum/DeviceTransfer.o
xcrun clang -arch arm64 -isysroot "$sdk" -miphoneos-version-min=15.0 \
  -dynamiclib -fobjc-arc -fblocks -O2 -DGUM_STATIC ios/backend/SAOStartupSaveInspection.m ios/backend/SAOExistingOwnedSaveValidation.m ios/backend/SAOExistingSaveArchive.m vendor/ios-gum/ExistingSaveService.o vendor/ios-gum/NativeEquipmentData.o vendor/ios-gum/NativeUserInfoData.o vendor/ios-gum/NativeOwnedSaveData.o \
  -Ivendor/ios-gum ios/bridge.m vendor/ios-gum/AccountMenuRuntime.o ios/backend/SAOExternalAssets.m ios/backend/SAOResourceRelease.m ios/backend/SAOScoutArt.m ios/backend/SAOScoutArtDownload.m vendor/ios-gum/TownPromoData.o vendor/ios-gum/TownPromoService.o vendor/ios-gum/ExternalAssetRuntime.o vendor/ios-gum/PvpRuntime.o ios/backend/SAOStartupLedger.m ios/backend/SAOPrivateOnlineBootstrap.m ios/backend/SAOFreshProfileOwner.m ios/backend/SAOTutorialState.m ios/backend/SAOStartupResources.m ios/backend/SAOStartupFileMap.m ios/backend/SAOBackendClient.m ios/backend/SAORequestContract.m ios/backend/SAOCoopContract.m vendor/ios-gum/native-callback.o vendor/ios-gum/mission-service.o vendor/ios-gum/gift-service.o vendor/ios-gum/ClaimService.o vendor/ios-gum/ClaimData.o vendor/ios-gum/NativeJSON.o vendor/ios-gum/NativeAppDefaults.o vendor/ios-gum/NativeProfileSnapshot.o vendor/ios-gum/OwnedProfileResumeService.o vendor/ios-gum/profile-resume-checkpoint.o vendor/ios-gum/ScoutCatalog.o vendor/ios-gum/ScoutService.o vendor/ios-gum/TutorialService.o vendor/ios-gum/libfrida-gum.a \
  vendor/ios-gum/PhotonOwnership.o vendor/ios-gum/StartupRuntime.o vendor/ios-gum/PhotonRuntime.o vendor/ios-gum/PhotonPrelude.o vendor/ios-gum/PublicNoticePage.o vendor/ios-gum/FreeShopPage.o vendor/ios-gum/QuestRankRuntime.o vendor/ios-gum/SkillRuntime.o vendor/ios-gum/GameplayRuntime.o vendor/ios-gum/GameplayData.o ios/backend/SAOQuestRankJournal.m vendor/ios-gum/QuestProgressRuntime.o ios/backend/SAOQuestClearQueue.m vendor/ios-gum/NativeFormationData.o vendor/ios-gum/ScoutDrawData.o vendor/ios-gum/WeaponScoutDrawData.o vendor/ios-gum/WeaponScoutWitness.o vendor/ios-gum/WeaponScoutCatalog.o vendor/ios-gum/WeaponScoutCoordinator.o vendor/ios-gum/WeaponScoutStartupCoordinator.o vendor/ios-gum/WeaponScoutService.o vendor/ios-gum/ScoutDrawService.o vendor/ios-gum/ScoutNativeCoordinator.o vendor/ios-gum/TutorialScoutCoordinator.o vendor/ios-gum/StartupService.o vendor/ios-gum/StartupProfileService.o vendor/ios-gum/PrivateOnlineBootstrap.o vendor/ios-gum/FreshOwnedProfileService.o vendor/ios-gum/FreshOwnedProfileData.o vendor/ios-gum/fresh-owned-import-journal.o vendor/ios-gum/StartupOwnedBinding.o vendor/ios-gum/NameService.o vendor/ios-gum/PhotonRouteService.o vendor/ios-gum/PhotonMessageService.o vendor/ios-gum/PhotonRoomPropertyService.o vendor/ios-gum/DownloadScreenService.o vendor/ios-gum/StartupFileService.o vendor/ios-gum/StartupCompletionService.o vendor/ios-gum/CoopJoinService.o vendor/ios-gum/CoopPartyService.o vendor/ios-gum/CoopSearchService.o vendor/ios-gum/scout-journal.o vendor/ios-gum/weapon-scout-journal.o vendor/ios-gum/scout-native-journal.o vendor/ios-gum/claim-native-journal.o -framework Foundation -framework UIKit -framework CoreGraphics -framework CoreText -framework SafariServices -framework WebKit -framework Security -lc++ -lresolv -ldl -lm -liconv -lpthread \
  vendor/ios-gum/DeviceTransfer.o -Wl,-install_name,@executable_path/Frameworks/SaomdBridge.dylib \
  -o artifacts/ios-bridge/SaomdBridge.dylib
codesign --remove-signature artifacts/ios-bridge/SaomdBridge.dylib
otool -L artifacts/ios-bridge/SaomdBridge.dylib > artifacts/ios-bridge/dependencies.txt
python3 - "$host_tests_passed" <<'PY'
import hashlib,json,pathlib,re,struct,sys
p=pathlib.Path('artifacts/ios-bridge/SaomdBridge.dylib'); data=p.read_bytes()
assert struct.unpack_from('<II',data)==(0xfeedfacf,0x100000c)
report={'mode':'diagnostic-only','frida_version':'17.24.3','sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'hook_offsets':['0x32a320','0x140858'],'on_device_verified':False,'online_features_enabled':False,'network_access':False,'save_writes':False}
report['host_tests_passed']=sys.argv[1]=='true'
hooks=re.findall(r'@"(0x[0-9a-f]+)"',pathlib.Path('ios/backend/SAOPrivateOnlineBootstrap.m').read_text())
assert len(hooks)==len(set(hooks))==159
report['private_online_bootstrap']={'capability_version':1,'required_bundle_identifier':'org.saomd.revival.private','accepted_private_bundle_identifiers':['org.saomd.revival.private','org.saomd.revival.private.signfix1','org.saomd.revival.private.startup3'],'iloader_team_suffix_supported':True,'required_hook_offsets':hooks,'info_fragment_sha256':hashlib.sha256(pathlib.Path('ios/PrivateOnlineInfo.plist').read_bytes()).hexdigest(),'diagnostic_bundle_enabled':False,'private_bundle_auto_enable':True,'explicit_info_opt_in_required':False,'info_override_supported':True,'startup_activation':'before-native-startup','photon_activation':'after-verified-native-owned-profile','registration_trigger':'native-profile-action','full_same_owner_resume':False,'same_owner_roster_checkpoint':True,'retained_native_profile_refresh':True,'physical_resume_verified':False,'profile_success_independent_of_sdk':True,'multiplayer_install_diagnostics':True,'original_registration_marker':1}
p.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
PY
