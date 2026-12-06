#include "FreshOwnedProfileData.hpp"
#include "ScoutDrawData.hpp"
#include "NativeCapacityDefaults.hpp"
#import "../backend/SAOCoopContract.h"
#include <stdexcept>
namespace {
void require(bool ok){if(!ok)throw std::invalid_argument("Pristine registered starter unavailable");}
bool number(id value,long long expected){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&[value doubleValue]==expected;}
}
NSDictionary *SAOFreshOwnedProfileData(NSDictionary *profile,NSDictionary *identity,NSDictionary *owner){
 require(SAOValidMultiplayerIdentity(identity,owner));
 auto mapping=SAOScoutNativeMapping(@[],profile); // Full shared owner/inventory validation.
 require([profile[@"player"][@"id"]isEqual:owner[@"player_id"]]&&[profile[@"player"][@"player_code"]isEqual:owner[@"player_code"]]);
 require(number(profile[@"formation_revision"],1)&&number(profile[@"player"][@"rank"],1)&&number(profile[@"player"][@"rank_exp"],0)&&number(profile[@"player"][@"diamonds"],0));
 require([profile[@"inventory"]count]==1&&[profile[@"party"]count]==1&&mapping.count==1);
 NSDictionary *character=profile[@"inventory"][0],*party=profile[@"party"][0];
 // Local registration trigger grants exactly11001 once. Never use a guessed
 // starter or discard a Scout/level/currency/formation change as "fresh".
 require(number(character[@"character_id"],11001)&&number(character[@"copies"],1)&&number(character[@"level"],1)&&number(character[@"rarity"],1));
 require(number(profile[@"favorite_character_id"],11001)&&number(party[@"slot"],1)&&number(party[@"character_id"],11001)&&
  [party[@"backend_owned_id"]isEqual:character[@"backend_owned_id"]]&&number(mapping[0][@"native_user_id"],1));
 NSString *name=profile[@"player"][@"display_name"];
 require([name isKindOfClass:NSString.class]&&[name dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO]&&
  [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length&&[name lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=128&&
  [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location==NSNotFound);
 NSNumber *wire=@(SAOMultiplayerWireUserID(identity,owner));
 NSMutableDictionary *info=[@{@"id":wire,@"name":name,@"rank":@1,@"rank_point":@0,@"current_party_id":@1} mutableCopy];
 id comment=profile[@"player"][@"profile_comment"];
 if(comment){
  require([comment isKindOfClass:NSString.class]&&[comment lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=256);
  info[@"comment"]=comment;
 }
 return @{@"user":@{@"info":SAONativeCapacityDefaults(info),@"data":@{}},
  @"character":@[@{@"id":@1,@"user_id":wire,@"master_character_id":@11001,@"level":@1}],
  @"party":@[@{@"party_id":@1,@"info":@[@{@"slot_id":@1,@"character_id":@1,@"assist_character_id":@0},
    @{@"slot_id":@2,@"character_id":@0,@"assist_character_id":@0},@{@"slot_id":@3,@"character_id":@0,@"assist_character_id":@0}]}],
  @"extra_party":@[],@"title":@[],@"equipment":@[],@"item":@[],@"function_lock":@[]};
}
