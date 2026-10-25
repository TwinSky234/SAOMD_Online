#import "../backend/SAOStartupLedger.h"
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
  NSSet *masters=[NSSet setWithArray:@[@3,@7]];
  require(![ledger recordOriginalTutorial:@9 owner:owner verifiedMasterIDs:masters error:&error]);
  require([ledger recordOriginalTutorial:@3 owner:owner verifiedMasterIDs:masters error:&error]);
  require([ledger recordOriginalTutorial:@7 owner:owner verifiedMasterIDs:masters error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require(ledger&&!error);
  require([[ledger snapshotForOwner:owner][@"tutorial_ids"] isEqual:@[@3,@7]]);
  require([ledger recordOriginalTutorial:@3 owner:owner verifiedMasterIDs:masters error:&error]);
  require(![ledger snapshotForOwner:@"22222222-2222-4222-8222-222222222222"]);
  require([ledger recordVerifiedResources:hash owner:owner error:&error]);
  require([ledger completeOriginalTutorialForOwner:owner error:&error]);
  ledger=[[SAOStartupLedger alloc]initWithURL:file error:&error];require([[ledger snapshotForOwner:owner][@"phase"] isEqual:@"COMPLETE"]);
  require(![ledger bindOwner:owner fingerprint:hash created:YES error:&error]);
  [@"corrupt" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];error=nil;
  require(![[SAOStartupLedger alloc]initWithURL:file error:&error]&&error);
  require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-startup-test-"]);
  [NSFileManager.defaultManager removeItemAtURL:root error:nil];
  printf("PASS: %u fresh-only startup persistence, resume and existing-account bypass assertions.\n",checks);
}return 0;}
