#include "../native/ClaimData.hpp"
#include "../native/NativeJSON.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool n){if(!n)std::abort();++checks;}
int main(){@autoreleasepool{
  NSDictionary *receipt=@{@"operation":@"claim",@"kind":@"normal",@"ids":@[@1001],@"received_diamonds":@6,
    @"ios_authoritative_diamonds":@29,@"unreceived_gift_count":@0,
    @"ios_authoritative_items":@[@{@"id":@201,@"master_item_id":@201,@"amount":@17}],
    @"current":@{@"diamond":@19,@"item":@[@{@"id":@201,@"master_item_id":@201,@"amount":@10}],
      @"title":@[@{@"id":@1001,@"master_title_id":@1001}]}};
  NSDictionary *native=SAOClaimNativeData(receipt,@"normal",@[@1001],NO);
  require([native[@"received_rewards"][@"diamond"] isEqual:@29]);
  require([native[@"received_rewards"][@"item"][0][@"amount"] isEqual:@17]);
  require([native[@"received_rewards"][@"title"][0][@"slot_id"] isEqual:@0]);
  require(!native[@"party"] && !native[@"profile"] && !native[@"current_party_id"]);
  auto map=saomd::nativeJSONMap(native);require(map.asMap().at("received_rewards").asMap().at("title").asVector().size()==1);
  for(NSDictionary *change in @[@{@"kind":@"daily"},@{@"ids":@[@2002]},@{@"ids":@[@1001,@1001]},
    @{@"ios_authoritative_diamonds":@YES},@{@"current":@{@"diamond":@19,@"item":@[],@"title":@[],@"formation_id":@1}}]){
    NSMutableDictionary *bad=[receipt mutableCopy];[bad addEntriesFromDictionary:change];
    bool rejected=false;try{SAOClaimNativeData(bad,@"normal",@[@1001],NO);}catch(const std::invalid_argument&){rejected=true;}require(rejected);
  }
  NSMutableDictionary *gift=[receipt mutableCopy];gift[@"kind"]=@"gifts";gift[@"received_gift_count"]=@1;gift[@"cannot_receive_gifts"]=@[];
  NSDictionary *g=SAOClaimNativeData(gift,@"gifts",@[@1001],YES);require([g[@"received_gift_count"] isEqual:@1] && !g[@"received_rewards"]);
  bool missingRejected=false;try{SAOClaimNativeData(gift,@"gifts",@[@1001,@1002],YES);}catch(const std::invalid_argument&){missingRejected=true;}require(missingRejected);
  gift[@"cannot_receive_gifts"]=@[@1002];require(SAOClaimNativeData(gift,@"gifts",@[@1001,@1002],YES)!=nil);
  gift[@"cannot_receive_gifts"]=@[@1001];bool rejected=false;
  try{SAOClaimNativeData(gift,@"gifts",@[@1001],YES);}catch(const std::invalid_argument&){rejected=true;}require(rejected);
  std::printf("PASS: %u claim selection, wallet and formation-isolation assertions.\n",checks);
}return 0;}
