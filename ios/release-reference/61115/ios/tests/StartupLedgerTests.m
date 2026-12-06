#import "../backend/SAOStartupLedger.h"
#import "../backend/SAOStartupCallbacks.h"
#import "../backend/SAOFreshEnrollment.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;static void require(BOOL n){if(!n)abort();++checks;}
int main(){@autoreleasepool{
  NSURL *root=[[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:[@"saomd-startup-test-" stringByAppendingString:NSUUID.UUID.UUIDString]];
  NSURL *file=[root URLByAppendingPathComponent:@"ledger.json"];NSError *error=nil;
  SAOStartupLedger *ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require(![ledger observeBeforeStartup:YES credentialExists:YES gameDataExists:NO formationExists:NO error:&error]);
  require(![ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:YES formationExists:NO error:&error]);
  require(![ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:YES error:&error]);
  require(![NSFileManager.defaultManager fileExistsAtPath:file.path]);
  require([ledger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&error]);
  NSString *hash=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0],*owner=@"11111111-1111-4111-8111-111111111111";
  require([ledger credentialWritten:hash error:&error]);
  require(![ledger bindOwner:owner fingerprint:hash created:NO error:&error]);
  require([ledger bindOwner:owner fingerprint:hash created:YES error:&error]);
  NSDictionary *registration=@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA",@"created":@YES};
  require([ledger recordOriginalRegistration:registration owner:owner error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require([[ledger snapshotForOwner:owner][@"original_registration"][@"player_code"] isEqual:@"SAO-AAAAAAAAAAAAAAAAAAAA"]);
  require([ledger recordOriginalRegistration:@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA",@"created":@NO} owner:owner error:&error]);
  require(![ledger recordOriginalRegistration:@{@"player_id":owner,@"player_code":@"SAO-BBBBBBBBBBBBBBBBBBBB",@"created":@YES} owner:owner error:&error]);
  NSDictionary *versions=@{@3:@1,@7:@2};
  NSDictionary *started=@{@"tutorial_type":@3,@"tutorial_version":@1,@"step":@0,@"clear_state":@0};
  require([ledger recordOriginalProgress:started owner:owner verifiedVersions:versions error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require([[ledger snapshotForOwner:owner][@"tutorial_progress"] isEqual:@[started]]);
  NSMutableDictionary *stepped=[started mutableCopy];stepped[@"step"]=@4;
  require([ledger recordOriginalProgress:stepped owner:owner verifiedVersions:versions error:&error]);
  require(![ledger recordOriginalProgress:started owner:owner verifiedVersions:versions error:&error]);
  NSMutableDictionary *lateStep=[stepped mutableCopy];lateStep[@"step"]=@2;
  require(![ledger recordOriginalProgress:lateStep owner:owner verifiedVersions:versions error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require([[ledger snapshotForOwner:owner][@"tutorial_progress"] isEqual:@[stepped]]);
  require([[ledger freshRegistrationState][@"original_flow_revision"]isEqual:@1]);
  // An old enrollment must not opt into new tutorial behavior merely because
  // the bridge was upgraded. Preserve its serialized state byte for byte.
  NSURL *legacyFile=[root URLByAppendingPathComponent:@"legacy.json"];
  NSMutableDictionary *legacy=[[ledger freshRegistrationState]mutableCopy];[legacy removeObjectForKey:@"original_flow_revision"];
  NSData *legacyBytes=[NSJSONSerialization dataWithJSONObject:legacy options:NSJSONWritingSortedKeys error:nil];
  require([legacyBytes writeToURL:legacyFile atomically:YES]);NSError *legacyError=nil;
  SAOStartupLedger *oldLedger=[[SAOStartupLedger alloc]initWithURL:legacyFile error:&legacyError];require(oldLedger&&!legacyError);
  require([oldLedger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:&legacyError]);
  require(![oldLedger freshRegistrationState][@"original_flow_revision"]);
  require([[NSData dataWithContentsOfURL:legacyFile]isEqual:legacyBytes]);
  legacy[@"original_flow_revision"]=@YES;
  require([[NSJSONSerialization dataWithJSONObject:legacy options:0 error:nil]writeToURL:legacyFile atomically:YES]);
  require(![[SAOStartupLedger alloc]initWithURL:legacyFile error:&legacyError]&&legacyError);
  for(NSDictionary *change in @[@{@"tutorial_version":@2},@{@"step":@YES},@{@"step":@-1},@{@"clear_state":@2},@{@"formation":@1}]){
    NSMutableDictionary *bad=[stepped mutableCopy];[bad addEntriesFromDictionary:change];
    require(![ledger recordOriginalProgress:bad owner:owner verifiedVersions:versions error:&error]);}
  NSMutableDictionary *cleared=[stepped mutableCopy];cleared[@"clear_state"]=@1;
  require([ledger recordOriginalProgress:cleared owner:owner verifiedVersions:versions error:&error]);
  require([ledger recordOriginalProgress:cleared owner:owner verifiedVersions:versions error:&error]);
  require(![ledger recordOriginalProgress:started owner:owner verifiedVersions:versions error:&error]);
  require(![ledger recordOriginalProgress:started owner:@"22222222-2222-4222-8222-222222222222" verifiedVersions:versions error:&error]);
  NSSet *masters=[NSSet setWithArray:@[@3,@7]];
  require(![ledger recordOriginalTutorial:@9 owner:owner verifiedMasterIDs:masters error:&error]);
  require([ledger recordOriginalTutorial:@3 owner:owner verifiedMasterIDs:masters error:&error]);
  require([ledger recordOriginalTutorial:@7 owner:owner verifiedMasterIDs:masters error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require([[ledger snapshotForOwner:owner][@"tutorial_ids"] isEqual:@[@3,@7]]);
  require([[ledger snapshotForOwner:owner][@"tutorial_progress"] isEqual:@[cleared]]);
  require([ledger recordOriginalTutorial:@3 owner:owner verifiedMasterIDs:masters error:&error]);
  require(![ledger snapshotForOwner:@"22222222-2222-4222-8222-222222222222"]);
  require([ledger recordVerifiedResources:hash owner:owner error:&error]);
  require([ledger completeOriginalTutorialForOwner:owner error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require([[ledger snapshotForOwner:owner][@"phase"] isEqual:@"COMPLETE"]);
  require(![ledger bindOwner:owner fingerprint:hash created:YES error:&error]);
  NSDictionary *transferredOwner=@{@"player_id":owner,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};
  NSDictionary *transferredTutorial=@{@"ids":@[@3],@"progress":@[cleared],@"complete":@YES};
  require(![ledger adoptDeviceTransferOwner:transferredOwner fingerprint:hash tutorial:transferredTutorial error:nil]);
  NSURL *transferFile=[root URLByAppendingPathComponent:@"transferred.json"];
  SAOStartupLedger *transferLedger=[[SAOStartupLedger alloc]initWithURL:transferFile error:nil];
  require([transferLedger observeBeforeStartup:YES credentialExists:NO gameDataExists:NO formationExists:NO error:nil]);
  NSString *enrollment=[transferLedger freshRegistrationState][@"enrollment"];
  require(![transferLedger adoptDeviceTransferOwner:transferredOwner fingerprint:hash
    tutorial:@{@"ids":@[],@"progress":@[cleared],@"complete":@YES} error:nil]);
  require([[transferLedger freshRegistrationState][@"phase"]isEqual:@"OBSERVED"]);
  require([transferLedger adoptDeviceTransferOwner:transferredOwner fingerprint:hash tutorial:transferredTutorial error:nil]);
  transferLedger=[[SAOStartupLedger alloc]initWithURL:transferFile error:nil];
  NSDictionary *adopted=[transferLedger snapshotForOwner:owner];
  require([adopted[@"device_transfer"]isEqual:@YES]&&[adopted[@"phase"]isEqual:@"COMPLETE"]);
  require([adopted[@"enrollment"]isEqual:enrollment]&&[adopted[@"tutorial_progress"]isEqual:@[cleared]]);
  require([transferLedger adoptDeviceTransferOwner:transferredOwner fingerprint:hash tutorial:transferredTutorial error:nil]);
  [@"corrupt" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];error=nil;
  require(![[SAOStartupLedger alloc]initWithURL:file error:&error]&&error);
  require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-startup-test-"]);
  [NSFileManager.defaultManager removeItemAtURL:root error:nil];
  printf("PASS: %u fresh-only startup persistence, resume and existing-account bypass assertions.\n",checks);
}return 0;}
