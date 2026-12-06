#include "WeaponScoutWitness.hpp"
#import <CommonCrypto/CommonDigest.h>
#import "../backend/SAOWeaponScoutJournal.h"
#include <stdexcept>
namespace {
void require(bool b){if(!b)throw std::invalid_argument("Weapon Scout snapshot unavailable");}
long long number(id n,long long low,long long high){
 require([n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID()&&
   [n doubleValue]>=low&&[n doubleValue]<=high&&[n doubleValue]==[n longLongValue]);return [n longLongValue];
}
NSString *hash(NSDictionary *body){NSData *data=[NSJSONSerialization dataWithJSONObject:body options:NSJSONWritingSortedKeys error:nil];
 require(data&&data.length<=8*1024*1024);unsigned char digest[32];CC_SHA256(data.bytes,(CC_LONG)data.length,digest);
 NSMutableString *out=[NSMutableString string];for(auto byte:digest)[out appendFormat:@"%02x",byte];return out;}
}
NSDictionary *SAOWeaponScoutWitness(NSDictionary *snapshot){
 require([snapshot isKindOfClass:NSDictionary.class]);
 NSDictionary *payload=snapshot[@"payload"],*formation=snapshot[@"formation"],*preferences=snapshot[@"preferences"];
 require([payload isKindOfClass:NSDictionary.class]&&[formation isKindOfClass:NSDictionary.class]&&[preferences isKindOfClass:NSDictionary.class]);
 require([payload[@"user"] isKindOfClass:NSDictionary.class]&&[payload[@"user"][@"info"] isKindOfClass:NSDictionary.class]);
 NSDictionary *info=payload[@"user"][@"info"];
 id uid=info[@"id"];require([uid isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)uid)!=CFBooleanGetTypeID());
 NSString *owner=[uid stringValue];require([owner rangeOfString:@"^[1-9][0-9]{0,19}$" options:NSRegularExpressionSearch].location!=NSNotFound&&
   [formation[@"native_owner"] isEqual:owner]);
 id digest=formation[@"formation_digest"];
 require([digest isKindOfClass:NSString.class]&&[digest rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location!=NSNotFound);
 number(info[@"current_party_id"],1,INT32_MAX);
 require([info[@"current_party_id"] isEqual:preferences[@"OfflinePartyId"]]&&[info[@"current_party_id"] isEqual:formation[@"selected_formation"]]);
 long long capacity=number(info[@"max_equipment_count"],1,10000),wallet=number(snapshot[@"wallet"],0,INT32_MAX);
 for(NSString *key in @[@"character",@"party",@"extra_party",@"equipment",@"item",@"title",@"function_lock"])
   require([payload[key] isKindOfClass:NSArray.class]&&[payload[key] count]<=10000);
 require([payload[@"character"] count]>0&&[payload[@"party"] count]>0&&[payload[@"equipment"] count]<=capacity);
 NSMutableArray *equipment=[payload[@"equipment"] mutableCopy];
 for(id row in equipment){require([row isKindOfClass:NSDictionary.class]&&[row count]==4);
   number(row[@"id"],1,INT32_MAX);number(row[@"master_equipment_id"],1,INT32_MAX);number(row[@"level"],1,1000);
   id favorite=row[@"favorite"];require([favorite isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)favorite)==CFBooleanGetTypeID());
 }
 [equipment sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"id"] compare:b[@"id"]];}];
 NSNumber *last=@0;for(NSDictionary *row in equipment){require([row[@"id"] compare:last]==NSOrderedDescending);last=row[@"id"];}
 // Everything outside the appended equipment vector is immutable during the
 // draw: complete characters/skills, equipped slots, items, titles and user
 // info. These full records are hashed locally, never sent to the service.
 NSMutableDictionary *preserved=[payload mutableCopy];[preserved removeObjectForKey:@"equipment"];
 return @{@"native_owner":owner,@"wallet":@(wallet),@"equipment_capacity":@(capacity),
   @"formation_digest":digest,@"character_digest":hash(preserved),@"equipment":equipment};
}
NSDictionary *SAOWeaponScoutProjectCheckpoint(NSDictionary *snapshot,NSDictionary *transaction){
 require([transaction isKindOfClass:NSDictionary.class]&&[@[@"APPLYING",@"CHECKPOINTED"] containsObject:transaction[@"phase"]]);
 NSDictionary *request=transaction[@"request"],*expected=SAOWeaponScoutExpectedWitness(request,transaction[@"receipt"],transaction[@"owner"]);
 require(expected!=nil);NSDictionary *observed=SAOWeaponScoutWitness(snapshot);
 if([observed isEqual:expected])return snapshot;
 NSMutableDictionary *initial=[expected mutableCopy];initial[@"wallet"]=request[@"expected_balance"];initial[@"equipment"]=request[@"equipment"];
 require([transaction[@"phase"] isEqual:@"APPLYING"]&&[observed isEqual:initial]);
 NSMutableDictionary *result=[snapshot mutableCopy],*payload=[snapshot[@"payload"] mutableCopy];
 payload[@"equipment"]=expected[@"equipment"];result[@"payload"]=payload;result[@"wallet"]=expected[@"wallet"];
 require([SAOWeaponScoutWitness(result) isEqual:expected]);return result;
}
