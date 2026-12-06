#include "../backend/SAOScoutNativeJournal.h"
#include "../native/ScoutNativeCoordinator.h"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool b){if(!b)std::abort();++checks;}
static NSDictionary *row(int master,int backend,int level,int copies){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"level":@(level),@"copies":@(copies),@"rarity":@5};}
static NSDictionary *mapping(int master,int backend,int native){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"native_user_id":@(native)};}
static NSDictionary *observed(BOOL applied,BOOL duplicate,NSString *formation){
  NSMutableArray *roster=[NSMutableArray arrayWithObject:@{@"native_user_id":@41,@"character_id":@1001,@"level":@80}];
  if(applied||duplicate)[roster addObject:@{@"native_user_id":@96,@"character_id":@35001,@"level":duplicate?@20:@1}];
  return @{@"native_owner":@"12345",@"formation_digest":formation,@"wallet":applied?@92:@100,@"roster":roster,
    @"items":duplicate?@[@{@"master_item_id":@2003,@"amount":applied?@60:@10}]:@[]};
}
int main(){@autoreleasepool{
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*digest=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  for(NSNumber *kind in @[@0,@1,@2,@3]){
    BOOL duplicate=[kind isEqual:@1],item=[kind isEqual:@3],currency=item||[kind isEqual:@2];
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"saomd-native-scout-" stringByAppendingString:NSUUID.UUID.UUIDString]]];
    SAOScoutNativeJournal *journal=[[SAOScoutNativeJournal alloc]initWithDirectory:root];
    require(![NSFileManager.defaultManager fileExistsAtPath:root.path]);
    NSMutableArray *inventory=[NSMutableArray arrayWithObject:row(1001,700,80,1)];
    NSMutableArray *oldNative=[NSMutableArray arrayWithObject:mapping(1001,700,41)];
    BOOL stepUp=!duplicate&&!currency;
    if(duplicate){[inventory addObject:row(35001,900,20,1)];[oldNative addObject:mapping(35001,900,96)];}
    NSDictionary *before=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,
      @"player":@{@"id":owner,@"diamonds":@100,@"profile_comment":@"Ready for battle",@"display_title_id":@15},@"formation_revision":@2,@"favorite_character_id":NSNull.null,
      @"party":@[@{@"slot":@1,@"character_id":@1001,@"backend_owned_id":@700}],@"inventory":inventory};
    NSMutableDictionary *after=[before mutableCopy];after[@"player"]=@{@"id":owner,@"diamonds":@92,@"profile_comment":@"Ready for battle",@"display_title_id":@15};
    after[@"inventory"]=@[row(1001,700,80,1),row(35001,900,duplicate?20:1,duplicate?2:1)];
    NSArray *nativeAfter=@[mapping(1001,700,41),mapping(35001,900,96)];
    NSDictionary *receipt=@{@"draw_id":@"22222222-2222-4222-8222-222222222222",@"banner_id":@"personal-client555",@"expected_catalog_digest":digest,
      @"cost":@25,@"balance":@75,@"results":@[@{@"character_id":@35001,@"rarity":@5,@"copies":duplicate?@2:@1,@"is_new":@(!duplicate),
        @"replace_item_id":duplicate?@2003:@0,@"replace_item_amount":duplicate?@50:@0}]};
    NSDictionary *selection=@{@"owner":owner,@"client_id":@555001,@"catalog_digest":digest,@"cost":@25,@"count":@1,
      @"pool":@[@{@"characterId":@35001,@"rarity":@5}]};
    if(stepUp){
      NSMutableArray *rolls=[NSMutableArray array];
      for(int copies=1;copies<=11;++copies)
        [rolls addObject:@{@"character_id":@35001,@"rarity":@5,@"copies":@(copies),@"is_new":@(copies==1),
          @"replace_item_id":copies==1?@0:@2003,@"replace_item_amount":copies==1?@0:@50}];
      after[@"inventory"]=@[row(1001,700,80,1),row(35001,900,1,11)];
      NSMutableDictionary *saved=[receipt mutableCopy];
      [saved addEntriesFromDictionary:@{@"cost":@8,@"balance":@92,@"results":rolls,
        @"scheduled_source_banner_id":@"personal-stepup-archive-21181-v3",@"scheduled_source_target_id":@21181,
        @"step_up":@{@"request":NSNull.null,@"step":@1,@"sequence":@1,@"revision":@1}}];receipt=saved;
      NSMutableDictionary *selected=[selection mutableCopy];
      [selected addEntriesFromDictionary:@{@"cost":@8,@"count":@11,@"client_id":@1600000001}];selection=selected;
    }
    NSString *key=@"scout_33333333-3333-4333-8333-333333333333";
    NSDictionary *nativeBefore=observed(NO,duplicate,digest),*nativeComplete=observed(YES,duplicate,digest);
    if(currency){
      key=item?@"item_scout_33333333-3333-4333-8333-333333333333":@"medal_33333333-3333-4333-8333-333333333333";
      NSMutableDictionary *unit=[row(35001,900,1,1)mutableCopy];unit[@"rarity"]=@4;
      after[@"player"]=before[@"player"];after[@"inventory"]=@[row(1001,700,80,1),unit];
      selection=@{@"owner":owner,@"client_id":@110087,@"cost":@10,@"count":@1,
        @"medal":@{@"id":@60023,@"revision":@1,@"before":@10},@"pool":@[@{@"characterId":@35001,@"rarity":@4}]};
      receipt=@{@"scope":@"registered-medal-scout",@"player_id":owner,@"draw_id":receipt[@"draw_id"],@"banner_id":@110087,
        @"cost":@10,@"medal_id":@60023,@"revision":@1,@"medals_before":@10,@"medals_after":@0,@"diamonds":@100,
        @"result":@{@"character_id":@35001,@"rarity":@4,@"copies":@1,@"is_new":@YES,@"replace_item_id":@0,@"replace_item_amount":@0}};
      NSNumber *payment=item?@60051:@60023,*starting=item?@1:@10;
      if(item){
        NSMutableDictionary *selected=[selection mutableCopy];
        [selected addEntriesFromDictionary:@{@"client_id":@1700060051,@"cost":@1,
          @"medal":@{@"id":payment,@"revision":@1,@"before":starting,@"event_id":@402702}}];
        selection=selected;
        receipt=@{@"scope":@"registered-item-scout",@"player_id":owner,@"draw_id":receipt[@"draw_id"],@"banner_id":@1700060051,
          @"event_id":@402702,@"cost":@1,@"item_id":payment,@"revision":@1,@"items_before":starting,@"items_after":@0,
          @"diamonds":@100,@"result":receipt[@"result"]};
      }
      NSMutableDictionary *initial=[nativeBefore mutableCopy],*complete=[nativeComplete mutableCopy];
      initial[@"items"]=@[@{@"master_item_id":payment,@"amount":starting}];nativeBefore=initial;
      complete[@"wallet"]=@100;nativeComplete=complete;
    }
    NSDictionary *transaction=@{@"schema":@1,@"owner":owner,@"request_key":key,@"phase":@"RECEIPT",@"formation_digest":digest,
      @"selection":selection,
      @"before":before,@"native_before":oldNative,@"receipt":receipt};
    NSError *error=nil;
    if(currency){
      NSMutableDictionary *wrongKey=[transaction mutableCopy];wrongKey[@"request_key"]=@"scout_33333333-3333-4333-8333-333333333333";
      require(![journal prepareTransaction:wrongKey profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
      error=nil;
    }
    if(item){
      NSMutableDictionary *wrongReceipt=[receipt mutableCopy];wrongReceipt[@"event_id"]=@402703;
      NSMutableDictionary *wrongTransaction=[transaction mutableCopy];wrongTransaction[@"receipt"]=wrongReceipt;
      error=nil;
      require(![journal prepareTransaction:wrongTransaction profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
      error=nil;
    }
    if(stepUp){
      NSMutableDictionary *complete=[nativeComplete mutableCopy];
      complete[@"items"]=@[@{@"master_item_id":@2003,@"amount":@500}];nativeComplete=complete;
      NSMutableDictionary *bad=[transaction mutableCopy],*wrong=[receipt mutableCopy];
      wrong[@"step_up"]=@{@"request":NSNull.null,@"step":@2,@"sequence":@2,@"revision":@1};
      bad[@"receipt"]=wrong;
      require(![journal prepareTransaction:bad profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
      error=nil;
    }
    NSMutableDictionary *unscoped=[transaction mutableCopy];unscoped[@"credential"]=@"not-allowed-in-native-intent";
    require(![journal prepareTransaction:unscoped profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
    error=nil;
    NSDictionary *saved=[journal prepareTransaction:transaction profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error];
    require(saved&&!error&&[saved[@"phase"] isEqual:@"INTENT"]&&[saved[@"expected"] isEqual:nativeComplete]);
    NSURL *file=[root URLByAppendingPathComponent:@"scout-native-application-v1.json"];
    require([NSFileManager.defaultManager fileExistsAtPath:file.path]);
    require([[NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil][NSFilePosixPermissions] unsignedIntValue]==0600);
    // Restart before native callback: original before state can be applied.
    journal=[[SAOScoutNativeJournal alloc]initWithDirectory:root];
    require([[journal decisionForOwner:owner requestKey:key observed:nativeBefore error:&error] isEqual:@"apply"]&&!error);
    // Crash halfway through (currency spent, reward/character still absent)
    // must never be treated as a completed operation or replay permission.
    NSMutableDictionary *partial=[nativeBefore mutableCopy];
    if(currency)partial[@"items"]=@[];else partial[@"wallet"]=@92;
    error=nil;require(![journal decisionForOwner:owner requestKey:key observed:partial error:&error]&&error);
    error=nil;require(![journal confirmForOwner:owner requestKey:key observed:partial error:&error]&&error);
    // Same key cannot replace its original witnesses after a restart.
    error=nil;saved=[journal prepareTransaction:transaction profile:after nativeMapping:nativeAfter observed:nativeComplete error:&error];
    require(saved&&!error&&[saved[@"before"] isEqual:nativeBefore]);
    NSMutableDictionary *renumbered=[transaction mutableCopy];renumbered[@"request_key"]=@"scout_44444444-4444-4444-8444-444444444444";
    error=nil;require(![journal prepareTransaction:renumbered profile:after nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
    // Restart after native application but BEFORE native ack: confirm only;
    // there is no second call to the original Scout consumer.
    journal=[[SAOScoutNativeJournal alloc]initWithDirectory:root];error=nil;
    require([[journal decisionForOwner:owner requestKey:key observed:nativeComplete error:&error] isEqual:@"confirm"]&&!error);
    error=nil;require([journal confirmForOwner:owner requestKey:key observed:nativeComplete error:&error]&&!error);
    journal=[[SAOScoutNativeJournal alloc]initWithDirectory:root];error=nil;
    require([[journal decisionForOwner:owner requestKey:key observed:nativeComplete error:&error] isEqual:@"confirm"]&&!error);
    require([journal confirmForOwner:owner requestKey:key observed:nativeComplete error:&error]);
    error=nil;require(![journal decisionForOwner:owner requestKey:key observed:nativeBefore error:&error]&&error);
    for(NSDictionary *change in @[@{@"formation_digest":[@"b" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0]},
      @{@"native_owner":@"999"},@{@"wallet":@0},@{@"items":@[@{@"master_item_id":@2003,@"amount":@61}]}]){
      NSMutableDictionary *foreign=[nativeComplete mutableCopy];[foreign addEntriesFromDictionary:change];error=nil;
      require(![journal decisionForOwner:owner requestKey:key observed:foreign error:&error]&&error);
    }
    error=nil;require(![journal decisionForOwner:@"55555555-5555-4555-8555-555555555555" requestKey:key observed:nativeComplete error:&error]&&error);
    error=nil;require(![journal decisionForOwner:owner requestKey:@"wrong" observed:nativeComplete error:&error]&&error);
    // A changed backend profile cannot rewrite this operation's receipt intent.
    NSMutableDictionary *changed=[after mutableCopy];changed[@"formation_revision"]=@1;error=nil;
    require(![journal prepareTransaction:transaction profile:changed nativeMapping:nativeAfter observed:nativeBefore error:&error]&&error);
    require([before[@"formation_revision"] isEqual:@2]&&[before[@"party"] isEqual:after[@"party"]]);
    NSURL *coordRoot=[root URLByAppendingPathComponent:@"coordinator"];
    SAOScoutNativeCoordinator *coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:[[SAOScoutNativeJournal alloc]initWithDirectory:coordRoot]];
    __block NSDictionary *live=nativeBefore;__block unsigned applications=0;
    SAOReadScoutWitness read=^NSDictionary *{return live;};
    SAOApplyScoutReceipt apply=^BOOL(NSDictionary *t,NSDictionary *p,NSArray *m){
      require([NSFileManager.defaultManager fileExistsAtPath:[coordRoot URLByAppendingPathComponent:@"scout-native-application-v1.json"].path]);
      require([t[@"request_key"] isEqual:key]&&[p isEqual:after]&&[m isEqual:nativeAfter]);++applications;live=nativeComplete;
      return NO; // Simulate native state applied, but callback never acknowledged.
    };
    error=nil;require(![coordinator applySavedTransaction:transaction profile:after mapping:nativeAfter readWitness:read apply:apply error:&error]&&error&&applications==1);
    coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:[[SAOScoutNativeJournal alloc]initWithDirectory:coordRoot]];
    error=nil;NSDictionary *resumed=[coordinator applySavedTransaction:transaction profile:after mapping:nativeAfter readWitness:read apply:apply error:&error];
    require(resumed&&!error&&[resumed[@"recovered_without_callback"] isEqual:@YES]&&applications==1);
    // Backend HYDRATED restart normalizes to the same immutable native intent.
    NSMutableDictionary *hydrated=[transaction mutableCopy];hydrated[@"phase"]=@"HYDRATED";hydrated[@"after"]=after;hydrated[@"native_after"]=nativeAfter;
    error=nil;require([coordinator applySavedTransaction:hydrated profile:after mapping:nativeAfter readWitness:read apply:apply error:&error]&&!error&&applications==1);
    [@"corrupt" writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nil];error=nil;
    require(![journal decisionForOwner:owner requestKey:key observed:nativeComplete error:&error]&&error);
    require([root.path hasPrefix:NSTemporaryDirectory()]&&[root.lastPathComponent hasPrefix:@"saomd-native-scout-"]);
    [NSFileManager.defaultManager removeItemAtURL:root error:nil];
  }
  printf("PASS: %u native Scout intent, partial-delivery, duplicate-item and restart assertions; temporary synthetic state only.\n",checks);
}return 0;}
