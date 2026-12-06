#include "../native/ScoutDrawData.hpp"
#include "../native/ScoutDrawDelivery.hpp"
#include "../native/TutorialScoutScreens.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool b){if(!b)std::abort();++checks;}
template<class F>const void *table(const F &f){void *p=nullptr;std::memcpy(&p,reinterpret_cast<const unsigned char *>(&f)+24,8);return *static_cast<void **>(p);}
static NSDictionary *row(int master,int backend,int level,int copies){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"level":@(level),@"copies":@(copies),@"rarity":@5};}
static NSDictionary *mapping(int master,int backend,int native){return @{@"character_id":@(master),@"backend_owned_id":@(backend),@"native_user_id":@(native)};}
int main(){@autoreleasepool{
  NSString *owner=@"11111111-1111-4111-8111-111111111111",*digest=[@"a" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
  NSDictionary *before=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,
    @"player":@{@"id":owner,@"diamonds":@100},@"formation_revision":@2,@"favorite_character_id":NSNull.null,
    @"party":@[@{@"slot":@1,@"character_id":@1001,@"backend_owned_id":@700}],@"inventory":@[row(1001,700,80,1)]};
  NSMutableDictionary *after=[before mutableCopy];after[@"player"]=@{@"id":owner,@"diamonds":@82}; // newer wallet, not the cached receipt's 75
  after[@"inventory"]=@[row(1001,700,80,1),row(35001,900,1,1)];
  NSDictionary *selection=@{@"owner":owner,@"client_id":@555001,@"catalog_digest":digest,@"cost":@25,@"count":@1,@"pool":@[@{@"characterId":@35001,@"rarity":@5}]};
  NSDictionary *newResult=@{@"character_id":@35001,@"rarity":@5,@"copies":@1,@"is_new":@YES,@"replace_item_id":@0,@"replace_item_amount":@0};
  NSDictionary *receipt=@{@"draw_id":@"22222222-2222-4222-8222-222222222222",@"banner_id":@"personal-client555",@"expected_catalog_digest":digest,
    @"cost":@25,@"balance":@75,@"results":@[newResult]};
  NSArray *nativeBefore=@[mapping(1001,700,41)],*nativeAfter=@[mapping(1001,700,41),mapping(35001,900,96)];
  NSArray *allocated=SAOScoutNativeMapping(nativeBefore,after);
  require([allocated isEqual:@[mapping(1001,700,41),mapping(35001,900,1)]]);
  require([SAOScoutNativeMapping(allocated,after) isEqual:allocated]);
  bool mappingRejected=false;try{SAOScoutNativeMapping(@[mapping(1001,701,41)],after);}catch(const std::invalid_argument&){mappingRejected=true;}require(mappingRejected);
  auto convert=[&](NSDictionary *r,NSDictionary *s,NSDictionary *a,NSArray *n){return SAOScoutDrawData(r,s,before,a,nativeBefore,n);};
  NSDictionary *data=convert(receipt,selection,after,nativeAfter);
  require([data[@"data"][@"remain_resource"] isEqual:@82]);require([data[@"data"][@"items"][0][@"user_data_id"] isEqual:@96]);
  require([data[@"data"][@"items"][0][@"master_data_id"] isEqual:@35001]);require([data[@"data"] count]==2);
  require([before[@"formation_revision"] isEqual:@2]&&[after[@"formation_revision"] isEqual:@2]);
  auto medalUnit=[row(34004,901,1,1)mutableCopy];medalUnit[@"rarity"]=@4;
  auto medalAfter=[before mutableCopy];medalAfter[@"inventory"]=@[row(1001,700,80,1),medalUnit];
  auto medalSelection=@{@"owner":owner,@"client_id":@110087,@"count":@1,@"cost":@10,
   @"medal":@{@"id":@60023,@"revision":@1,@"before":@12},@"pool":@[@{@"characterId":@34004,@"rarity":@4}]};
  auto medalReceipt=@{@"scope":@"registered-medal-scout",@"player_id":owner,@"draw_id":receipt[@"draw_id"],@"banner_id":@110087,
   @"revision":@1,@"cost":@10,@"medal_id":@60023,@"medals_before":@12,@"medals_after":@2,@"diamonds":@100,
   @"result":@{@"character_id":@34004,@"rarity":@4,@"copies":@1,@"is_new":@YES,@"replace_item_id":@0,@"replace_item_amount":@0}};
  auto medalIDs=@[mapping(1001,700,41),mapping(34004,901,96)];
  auto medalData=convert(medalReceipt,medalSelection,medalAfter,medalIDs);
  require([medalData[@"data"][@"remain_resource"]isEqual:@2]);
  require([medalData[@"data"][@"items"][0][@"user_data_id"]isEqual:@96]);
  require([medalData[@"data"][@"items"][0][@"item_type"]isEqual:@5]);
  for(NSDictionary *change in @[@{@"medal_id":@60022},@{@"medals_after":@12},@{@"diamonds":@90},@{@"revision":@2}]){
   auto bad=[medalReceipt mutableCopy];[bad addEntriesFromDictionary:change];bool denied=false;
   try{convert(bad,medalSelection,medalAfter,medalIDs);}catch(const std::invalid_argument&){denied=true;}require(denied);
  }
  for(NSDictionary *change in @[@{@"expected_catalog_digest":@"bad"},@{@"cost":@0},@{@"balance":@100},@{@"results":@[]},
    @{@"results":@[@{@"character_id":@35001,@"rarity":@5,@"copies":@1,@"is_new":@NO,@"replace_item_id":@0,@"replace_item_amount":@0}]}]){
    NSMutableDictionary *bad=[receipt mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{convert(bad,selection,after,nativeAfter);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  for(NSDictionary *change in @[@{@"formation_revision":@1},@{@"party":@[@{@"slot":@1,@"character_id":@35001,@"backend_owned_id":@900}]},
    @{@"player":@{@"id":@"33333333-3333-4333-8333-333333333333",@"diamonds":@82}},
    @{@"inventory":@[row(1001,700,1,1),row(35001,900,1,1)]},@{@"inventory":@[row(1001,700,80,2),row(35001,900,1,1)]},
    @{@"inventory":@[row(1001,700,80,1),row(35001,900,2,1)]}]){
    NSMutableDictionary *bad=[after mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{convert(receipt,selection,bad,nativeAfter);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  for(NSArray *bad in @[@[mapping(1001,700,1),mapping(35001,900,96)],@[mapping(1001,700,41)],@[mapping(1001,700,41),mapping(35001,900,41)]]){
    bool stopped=false;try{convert(receipt,selection,after,bad);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  // A duplicate uses the existing native ID; it cannot replace the leader.
  NSMutableDictionary *duplicate=[receipt mutableCopy];duplicate[@"results"]=@[@{@"character_id":@1001,@"rarity":@5,@"copies":@2,@"is_new":@NO,@"replace_item_id":@2003,@"replace_item_amount":@50}];
  NSMutableDictionary *duplicateSelection=[selection mutableCopy];duplicateSelection[@"pool"]=@[@{@"characterId":@1001,@"rarity":@5}];
  NSMutableDictionary *duplicateAfter=[before mutableCopy];duplicateAfter[@"player"]=@{@"id":owner,@"diamonds":@75};duplicateAfter[@"inventory"]=@[row(1001,700,80,2)];
  NSDictionary *dup=convert(duplicate,duplicateSelection,duplicateAfter,nativeBefore);
  require([dup[@"data"][@"items"][0][@"user_data_id"] isEqual:@41]);require([dup[@"data"][@"items"][0][@"character_replace_item_id"] isEqual:@2003]);
  require([dup[@"data"][@"items"][0][@"level"] isEqual:@80]);
  // Eleven results can repeat a master. Check each intermediate copy count,
  // then reconcile the final roster once; existing local IDs stay stable.
  NSMutableDictionary *batchBefore=[before mutableCopy];batchBefore[@"player"]=@{@"id":owner,@"diamonds":@1000};
  NSMutableDictionary *batchAfter=[before mutableCopy];batchAfter[@"player"]=@{@"id":owner,@"diamonds":@800};batchAfter[@"inventory"]=@[row(1001,700,80,12)];
  NSMutableDictionary *batchSelection=[duplicateSelection mutableCopy];batchSelection[@"cost"]=@250;batchSelection[@"count"]=@11;
  NSMutableArray *batchResults=[NSMutableArray array];for(int i=0;i<11;++i){NSMutableDictionary *entry=[duplicate[@"results"][0] mutableCopy];entry[@"copies"]=@(i+2);[batchResults addObject:entry];}
  NSMutableDictionary *batchReceipt=[duplicate mutableCopy];batchReceipt[@"cost"]=@250;batchReceipt[@"balance"]=@750;batchReceipt[@"results"]=batchResults;
  NSDictionary *batch=SAOScoutDrawData(batchReceipt,batchSelection,batchBefore,batchAfter,nativeBefore,nativeBefore);
  require([batch[@"data"][@"items"] count]==11);require([batch[@"data"][@"items"][10][@"total"] isEqual:@12]);
  require([batch[@"data"][@"items"][10][@"user_data_id"] isEqual:@41]);
  NSMutableDictionary *wrongCopies=[batchResults[5] mutableCopy];wrongCopies[@"copies"]=@99;batchResults[5]=wrongCopies;bool batchStopped=false;
  try{SAOScoutDrawData(batchReceipt,batchSelection,batchBefore,batchAfter,nativeBefore,nativeBefore);}catch(const std::invalid_argument&){batchStopped=true;}require(batchStopped);
  unsigned calls=0;alignas(8) unsigned char borrowed[112]{};auto *pointer=reinterpret_cast<saomd::OriginalLotteryResult *>(borrowed);
  std::function<void(saomd::OriginalLotteryResult &,bool,std::int32_t,const std::string &)> callback=[&](auto &value,bool ok,int code,const std::string &message){
    require(&value==pointer&&ok&&code==200&&message.empty());++calls;};
  saomd::ScoutDrawDelivery delivery(&callback,table(callback));
  saomd::NativeValueMap map;map.emplace("test",saomd::NativeValue::unsignedInteger(static_cast<unsigned int>(reinterpret_cast<std::uintptr_t>(pointer)&0xffffffff)));
  // Separate fake parser proves reference forwarding and borrowed lifetime;
  // the original ARM64 decoder is exercised by verify_ios_claim_parser.py.
  static saomd::OriginalLotteryResult *result;result=pointer;
  auto parser=[](void *p,void *http,const saomd::NativeValueMap *,const std::int32_t *code){require(!http&&*code==200);
    static_cast<saomd::ScoutDrawHTTPClosure *>(p)->completion(*result,true,200,"");};
  require(delivery.deliver(map,parser));require(calls==1);
  unsigned presentations=0;saomd::ScoutDrawDelivery recovered(&callback,table(callback));
  require(recovered.present(map,parser,[&](auto &value,bool ok,int code,const std::string &message){
    require(&value==pointer&&ok&&code==200&&message.empty());++presentations;
  }));
  require(presentations==1&&calls==1&&recovered.consumed()); // UI replay cannot hydrate/grant again.
  bool replayStopped=false;try{recovered.present(map,parser,{});}catch(const std::invalid_argument&){replayStopped=true;}require(replayStopped);
  bool stopped=false;try{delivery.deliver(map,parser);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  unsigned failures=0;std::function<void(saomd::OriginalLotteryResult &,bool,std::int32_t,const std::string &)> failure=[&](auto &value,bool ok,int code,const std::string &){require(!ok&&code==503 && &value==pointer);++failures;};
  saomd::ScoutDrawDelivery rejected(&failure,table(failure));
  auto unavailable=[](void *p,void *,const saomd::NativeValueMap *body,const std::int32_t *code){require(body->empty()&&*code==503);static_cast<saomd::ScoutDrawHTTPClosure *>(p)->completion(*result,false,*code,"");};
  rejected.fail(unavailable);rejected.fail(unavailable);require(rejected.consumed()&&failures==1); // no stuck callback or second response
  NSDictionary *banner=@{@"info":@{@"id":@4005,@"type":@4,@"name":@"Free Tutorial Scout",
   @"description":@"One free five-star character. Private reconstruction; seven characters with equal odds.",
   @"button_image_path":@"",@"opened_at":@0,@"closed_at":@2147483647,@"step":@0,@"step_type":@[],@"label_image":@[]},
   @"item":@[],@"price_list":@[@{@"consume_type":@1,@"consume_master_item_id":@0,@"remain_limit_count":@1,@"count_type":@1,@"price":@0,@"bonus_item_id":@0}]};
  NSDictionary *catalog=@{@"version":@1,@"build":@555,@"scope":@"reconstructed-free-tutorial-scout",@"revision":@"approximate-seven-v1",@"cost":@0,@"player_id":owner,@"eligible":@YES,@"claimed":@NO,@"banner":banner};
  auto entry=SAOTutorialScoutCatalogEntry(catalog,owner,@"/verified/tutorial.png");
  require(SAOTutorialScoutGuideOnly(catalog,0));
  auto used=[catalog mutableCopy];used[@"claimed"]=@YES;
  require(SAOTutorialScoutGuideOnly(used,3));require(!SAOTutorialScoutGuideOnly(used,4));require(!SAOTutorialScoutGuideOnly(used,0));
  require([entry[@"info"][@"type"]isEqual:@4]&&[entry[@"info"][@"button_image_path"]isEqual:@"/verified/tutorial.png"]);
  auto only=SAOTutorialScoutOnlyCatalog(catalog,owner,@"/verified/tutorial.png",@{@"function_lock_7":@YES,@"function_lock_2":@YES,@"function_lock_9":@NO,@"OfflinePartyId":@2});
  require([only[@"lottery_list"]count]==1&&[only[@"lottery_list"][0][@"info"][@"id"]isEqual:@4005]);
  require([only[@"lottery_list"][0][@"info"][@"type"]isEqual:@4]&&[only[@"function_lock"]isEqual:@[@2,@7]]);
  bool badLock=false;try{SAOTutorialScoutOnlyCatalog(catalog,owner,@"/verified/tutorial.png",@{@"function_lock_invalid":@YES});}catch(const std::invalid_argument&){badLock=true;}require(badLock);
  for(NSDictionary *change in @[@{@"eligible":@NO},@{@"player_id":@"foreign"},@{@"cost":@1},@{@"banner":@{}}]){
   NSMutableDictionary *bad=[catalog mutableCopy];[bad addEntriesFromDictionary:change];bool denied=false;
   try{SAOTutorialScoutCatalogEntry(bad,owner,@"/verified/tutorial.png");}catch(...){denied=true;}require(denied);
  }
  // Dedicated tutorial receipt: one zero-cost five-star, keeping the already
  // played starter's level and the selected party. No paid-draw receipt spoof.
  NSMutableDictionary *starter=[row(11001,700,3,1)mutableCopy];starter[@"rarity"]=@1;
  NSMutableDictionary *fresh=[before mutableCopy];fresh[@"inventory"]=@[starter];fresh[@"favorite_character_id"]=@11001;
  fresh[@"party"]=@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@700}];
  NSMutableDictionary *claimed=[fresh mutableCopy];claimed[@"inventory"]=@[starter,row(35001,900,1,1)];
  claimed[@"player"]=@{@"id":owner,@"diamonds":@107}; // a refreshed top-up does not become a tutorial charge
  NSDictionary *freeReceipt=@{@"version":@1,@"build":@555,@"scope":@"reconstructed-free-tutorial-scout",@"revision":@"approximate-seven-v1",
    @"player_id":owner,@"claim_id":@"22222222-2222-4222-8222-222222222222",@"cost":@0,@"diamonds":@100,
    @"master_id":@35001,@"backend_owned_id":@900,@"starter_backend_id":@700,@"starter_level":@3,@"replayed":@NO};
  NSArray *starterIDs=@[mapping(11001,700,1)],*claimedIDs=@[mapping(11001,700,1),mapping(35001,900,2)];
  auto freeData=SAOTutorialScoutDrawData(freeReceipt,fresh,claimed,starterIDs,claimedIDs);
  require([freeData[@"data"][@"remain_resource"]isEqual:@107]);
  require([freeData[@"data"][@"items"]count]==1&&[freeData[@"data"][@"items"][0][@"animation_rarity"]isEqual:@5]);
  require([freeData[@"data"][@"items"][0][@"user_data_id"]isEqual:@2]);
  for(NSDictionary *change in @[@{@"cost":@1},@{@"build":@609},@{@"revision":@"other"},@{@"scope":@"paid-scout"},
    @{@"player_id":@"33333333-3333-4333-8333-333333333333"},@{@"claim_id":@"bad"},@{@"replayed":@1},
    @{@"master_id":@1001},@{@"starter_level":@1},@{@"starter_backend_id":@701},@{@"backend_owned_id":@901},@{@"diamonds":@99}]){
    NSMutableDictionary *bad=[freeReceipt mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{SAOTutorialScoutDrawData(bad,fresh,claimed,starterIDs,claimedIDs);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  for(NSDictionary *change in @[@{@"formation_revision":@1},@{@"favorite_character_id":@35001},
    @{@"party":@[@{@"slot":@1,@"character_id":@35001,@"backend_owned_id":@900}]},
    @{@"inventory":@[row(11001,700,1,1),row(35001,900,1,1)]},
    @{@"inventory":@[starter,row(35001,900,2,1)]},@{@"inventory":@[starter,row(35001,900,1,2)]}]){
    NSMutableDictionary *bad=[claimed mutableCopy];[bad addEntriesFromDictionary:change];bool stopped=false;
    try{SAOTutorialScoutDrawData(freeReceipt,fresh,bad,starterIDs,claimedIDs);}catch(const std::invalid_argument&){stopped=true;}require(stopped);
  }
  NSMutableDictionary *retry=[freeReceipt mutableCopy];retry[@"replayed"]=@YES;
  require([SAOTutorialScoutDrawData(retry,fresh,claimed,starterIDs,claimedIDs)isEqual:freeData]);
  bool tutorialDuplicateRejected=false;try{SAOTutorialScoutDrawData(retry,claimed,claimed,claimedIDs,claimedIDs);}catch(const std::invalid_argument&){tutorialDuplicateRejected=true;}require(tutorialDuplicateRejected);
  for(NSNumber *master in @[@35001,@65001,@25001,@25002,@85001,@145001,@105003]){
    NSMutableDictionary *receipt=[freeReceipt mutableCopy];receipt[@"master_id"]=master;
    NSMutableDictionary *profile=[claimed mutableCopy];profile[@"inventory"]=@[starter,row(master.intValue,900,1,1)];
    NSArray *ids=@[mapping(11001,700,1),mapping(master.intValue,900,2)];
    require([SAOTutorialScoutDrawData(receipt,fresh,profile,starterIDs,ids)[@"data"][@"items"][0][@"master_data_id"]isEqual:master]);
  }
  require([fresh[@"inventory"][0][@"level"]isEqual:@3]&&[fresh[@"formation_revision"]isEqual:claimed[@"formation_revision"]]);
  std::printf("PASS: %u Scout receipt, stable native IDs, formation isolation and result callback assertions; no draw.\n",checks);
}return 0;}
