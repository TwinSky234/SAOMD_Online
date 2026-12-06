#import "../backend/SAOClaimNativeJournal.h"
#include "../native/ClaimData.hpp"
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
static unsigned checks;static void require(bool value){if(!value)std::abort();++checks;}
int main(){@autoreleasepool{
 NSString *owner=@"24c548aa-4ab9-4656-9adf-106c8dd3221f",*key=@"24c548aa-4ab9-4656-9adf-106c8dd32220";
 NSString *formation=[@"" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0];
 NSDictionary *before=SAOClaimWitness(@{@"native_owner":@"77",@"formation_digest":formation,@"wallet":@14,@"gift_count":@1,
  @"items":@[@{@"master_item_id":@1001,@"amount":@0},@{@"master_item_id":@2002,@"amount":@1}],
  @"titles":@[@{@"id":@500,@"master_title_id":@102,@"slot_id":@1,@"received_time":@123,@"party_ids":@[@2]}],
  @"normal_missions":@[@{@"id":@1001,@"status":@1}],@"daily_missions":@[@{@"id":@1002,@"status":@1}]});
 NSDictionary *receipt=@{@"player_id":owner,@"ios_request_key":key,@"operation":@"claim",@"kind":@"normal",@"ids":@[@1001],@"received_diamonds":@5,@"ios_authoritative_diamonds":@19,
  @"unreceived_gift_count":@1,@"ios_authoritative_items":@[@{@"master_item_id":@1001,@"amount":@50}],
  @"current":@{@"diamond":@5,@"item":@[@{@"id":@96,@"master_item_id":@1001,@"amount":@50}],@"title":@[@{@"id":@777,@"master_title_id":@101}]}};
 NSDictionary *after=SAOClaimExpectedWitness(receipt,@"normal",@[@1001],NO,before);
 require([after[@"wallet"]isEqual:@19]&&[after[@"items"][0][@"amount"]isEqual:@50]&&[after[@"items"][1][@"amount"]isEqual:@1]);
 require([after[@"titles"][0]isEqual:before[@"titles"][0]]&&[after[@"titles"][1][@"id"]isEqual:@777]&&[after[@"titles"][1][@"slot_id"]isEqual:@0]);
 require([after[@"normal_missions"][0][@"status"]isEqual:@2]&&[after[@"daily_missions"]isEqual:before[@"daily_missions"]]&&[after[@"gift_count"]isEqual:@1]);
 require([after[@"formation_digest"]isEqual:formation]&&[after[@"native_owner"]isEqual:@"77"]);
 NSURL *root=[[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES]URLByResolvingSymlinksInPath];
 auto journal=[[SAOClaimNativeJournal alloc]initWithDirectory:root];
 auto intent=[journal prepareOwner:owner key:key kind:@"normal" selection:@[@1001] all:NO receipt:receipt before:before error:nil];require(intent!=nil);
 require([[journal decision:intent observed:before error:nil]isEqual:@"apply"]&&[[journal decision:intent observed:after error:nil]isEqual:@"confirm"]);
 auto restarted=[[SAOClaimNativeJournal alloc]initWithDirectory:root];auto saved=[restarted readOwner:owner key:key error:nil];require([saved isEqual:intent]);
 require([[restarted prepareOwner:owner key:key kind:@"normal" selection:@[@1001] all:NO receipt:receipt before:after error:nil]isEqual:intent]);
 require([[restarted decision:saved observed:after error:nil]isEqual:@"confirm"]); // Never requires another native grant.
 NSMutableDictionary *partial=[before mutableCopy];partial[@"wallet"]=@19;require(![restarted decision:saved observed:partial error:nil]);
 partial=[after mutableCopy];partial[@"titles"]=before[@"titles"];require(![restarted decision:saved observed:partial error:nil]);
 partial=[after mutableCopy];partial[@"native_owner"]=@"78";require(![restarted decision:saved observed:partial error:nil]);
 partial=[after mutableCopy];partial[@"formation_digest"]=[@"" stringByPaddingToLength:64 withString:@"b" startingAtIndex:0];require(![restarted decision:saved observed:partial error:nil]);
 NSMutableDictionary *changed=[receipt mutableCopy];changed[@"ios_authoritative_diamonds"]=@20;
 require(![restarted prepareOwner:owner key:key kind:@"normal" selection:@[@1001] all:NO receipt:changed before:before error:nil]);
 require(![restarted prepareOwner:owner key:@"../escape" kind:@"normal" selection:@[@1001] all:NO receipt:receipt before:before error:nil]);
 // A single Mission consumer marks its captured selected ID even when the
 // server reports no newly received IDs; Claim All uses the returned ID list.
 NSMutableDictionary *noReward=[receipt mutableCopy];noReward[@"ids"]=@[];noReward[@"received_diamonds"]=@0;noReward[@"ios_authoritative_diamonds"]=@14;noReward[@"ios_authoritative_items"]=@[];
 noReward[@"current"]=@{@"diamond":@14,@"item":@[],@"title":@[]};
 auto noRewardSingle=SAOClaimExpectedWitness(noReward,@"normal",@[@1001],NO,before);
 require([noRewardSingle[@"normal_missions"][0][@"status"]isEqual:@2]);
 require([SAOClaimExpectedWitness(noReward,@"normal",@[],YES,before)isEqual:before]);
 // Duplicate title IDs never become another callback application.
 bool rejected=false;try{SAOClaimExpectedWitness(receipt,@"normal",@[@1001],NO,after);}catch(const std::exception&){rejected=true;}require(rejected);
 NSURL *file=[root URLByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@.plist",owner,key]];NSData *original=[NSData dataWithContentsOfURL:file];require(original.length>0);
 NSMutableData *broken=[original mutableCopy];((unsigned char *)broken.mutableBytes)[0]^=1;[broken writeToURL:file atomically:YES];require(![restarted readOwner:owner key:key error:nil]);
 require(![restarted prepareOwner:owner key:key kind:@"normal" selection:@[@1001] all:NO receipt:receipt before:before error:nil]);require([[NSData dataWithContentsOfURL:file]isEqual:broken]);
 [original writeToURL:file atomically:YES];require([[restarted readOwner:owner key:key error:nil]isEqual:intent]);
 NSMutableDictionary *gift=[receipt mutableCopy];gift[@"kind"]=@"gifts";gift[@"received_gift_count"]=@1;gift[@"cannot_receive_gifts"]=@[];
 auto giftAfter=SAOClaimExpectedWitness(gift,@"gifts",@[@1001],YES,before);require([giftAfter[@"gift_count"]isEqual:@0]&&[giftAfter[@"normal_missions"]isEqual:before[@"normal_missions"]]);
 NSURL *link=[root.URLByDeletingLastPathComponent URLByAppendingPathComponent:[@"claim-link-" stringByAppendingString:NSUUID.UUID.UUIDString]];
 require([NSFileManager.defaultManager createSymbolicLinkAtPath:link.path withDestinationPath:root.path error:nil]);
 auto linked=[[SAOClaimNativeJournal alloc]initWithDirectory:link];require(![linked readOwner:owner key:key error:nil]);
 [NSFileManager.defaultManager removeItemAtURL:link error:nil];[NSFileManager.defaultManager removeItemAtURL:root error:nil];
 printf("PASS: %u claim title/material expectations, durable restart, partial-state, duplicate-grant and corruption assertions.\n",checks);
}return 0;}
