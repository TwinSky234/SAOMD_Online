#pragma once
#import <Foundation/Foundation.h>
#include <stdexcept>
namespace saomd {
inline NSArray *tutorialScoutMasters(){return @[@35001,@65001,@25001,@25002,@85001,@145001,@105003];}
inline NSDictionary *tutorialScoutSelection(NSString *owner){
  NSMutableArray *pool=[NSMutableArray array];for(NSNumber *master in tutorialScoutMasters())[pool addObject:@{@"characterId":master,@"rarity":@5}];
  return @{@"owner":owner,@"client_id":@4005,@"revision":@"approximate-seven-v1",@"cost":@0,@"count":@1,@"pool":pool};
}
inline void tutorialScoutBeforeWitness(NSDictionary *p,NSArray *mapping,NSDictionary *w,NSString *formation){
  auto need=[](bool b){if(!b)throw std::invalid_argument("Beginner Scout native before-state unavailable");};
  auto integer=[&](id n,long long lo,long long hi){need([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&[n doubleValue]>=lo&&[n doubleValue]<=hi&&[n doubleValue]==[n longLongValue]);};
  need([w isKindOfClass:NSDictionary.class]&&w.count==5&&[w[@"native_owner"]isKindOfClass:NSString.class]&&
    [w[@"native_owner"]rangeOfString:@"^(0|[1-9][0-9]{0,19})$" options:NSRegularExpressionSearch].location!=NSNotFound&&
    [formation isKindOfClass:NSString.class]&&[formation rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location!=NSNotFound&&
    [w[@"formation_digest"]isEqual:formation]&&[w[@"wallet"]isEqual:p[@"player"][@"diamonds"]]&&
    [p[@"inventory"]count]==1&&[mapping isKindOfClass:NSArray.class]&&mapping.count==1&&
    [w[@"roster"]isKindOfClass:NSArray.class]&&[w[@"roster"]count]==1&&[w[@"items"]isKindOfClass:NSArray.class]&&[w[@"items"]count]<=10000);
  NSDictionary *starter=p[@"inventory"][0],*map=mapping[0];
  integer(w[@"wallet"],0,INT32_MAX);
  need([w[@"roster"][0]isEqual:@{@"native_user_id":map[@"native_user_id"],@"character_id":@11001,@"level":starter[@"level"]}]);
  NSMutableSet *seen=[NSMutableSet set];for(NSDictionary *item in w[@"items"]){
    need([item isKindOfClass:NSDictionary.class]&&item.count==2);integer(item[@"master_item_id"],1,INT32_MAX);integer(item[@"amount"],0,INT32_MAX);
    need(![seen containsObject:item[@"master_item_id"]]);[seen addObject:item[@"master_item_id"]];
  }
}
inline void tutorialScoutReceipt(NSDictionary *r,NSDictionary *before){
  auto need=[](bool b){if(!b)throw std::invalid_argument("Invalid one-time beginner Scout receipt");};
  auto integer=[&](id n,long long lo,long long hi){need([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
    [n doubleValue]>=lo&&[n doubleValue]<=hi&&[n doubleValue]==[n longLongValue]);};
  auto uuid=[&](id s){need([s isKindOfClass:NSString.class]&&[s rangeOfString:@"^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$" options:NSRegularExpressionSearch].location!=NSNotFound);};
  NSArray *fields=@[@"version",@"build",@"scope",@"revision",@"player_id",@"claim_id",@"cost",@"diamonds",@"master_id",@"backend_owned_id",@"starter_backend_id",@"starter_level",@"replayed"];
  need([r isKindOfClass:NSDictionary.class]&&r.count==fields.count);for(id key in r)need([fields containsObject:key]);
  integer(r[@"version"],1,1);integer(r[@"build"],555,555);integer(r[@"cost"],0,0);integer(r[@"diamonds"],0,INT32_MAX);
  integer(r[@"master_id"],1,INT32_MAX);integer(r[@"backend_owned_id"],1,INT32_MAX);integer(r[@"starter_backend_id"],1,INT32_MAX);integer(r[@"starter_level"],1,1000);
  uuid(r[@"player_id"]);uuid(r[@"claim_id"]);
  need([r[@"scope"]isEqual:@"reconstructed-free-tutorial-scout"]&&[r[@"revision"]isEqual:@"approximate-seven-v1"]&&
    [tutorialScoutMasters()containsObject:r[@"master_id"]]&&[r[@"player_id"]isEqual:before[@"player"][@"id"]]&&
    [r[@"diamonds"]isEqual:before[@"player"][@"diamonds"]]&&[before[@"inventory"]count]==1);
  NSDictionary *starter=before[@"inventory"][0];
  need([starter[@"character_id"]isEqual:@11001]&&[starter[@"rarity"]isEqual:@1]&&[starter[@"copies"]isEqual:@1]&&
    [starter[@"backend_owned_id"]isEqual:r[@"starter_backend_id"]]&&[starter[@"level"]isEqual:r[@"starter_level"]]&&
    ![r[@"backend_owned_id"]isEqual:r[@"starter_backend_id"]]&&[r[@"replayed"]isKindOfClass:NSNumber.class]&&
    CFGetTypeID((__bridge CFTypeRef)r[@"replayed"])==CFBooleanGetTypeID());
}
}
