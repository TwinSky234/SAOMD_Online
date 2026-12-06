#import "WeaponScoutStartupCoordinator.h"
#import "WeaponScoutWitness.hpp"
#import "../backend/SAOWeaponScoutJournal.h"
#include <stdexcept>
namespace {
NSError *pending(){return [NSError errorWithDomain:@"org.saomd.weapon-startup-recovery" code:1
 userInfo:@{NSLocalizedDescriptionKey:@"Weapon recovery remains pending; saved account preserved"}];}
}
@implementation SAOWeaponScoutStartupCoordinator {BOOL _busy;}
- (void)resumeWithClient:(SAOBackendClient *)client readCheckpoint:(SAOReadWeaponCheckpoint)readCheckpoint
    load:(SAOLoadWeaponCheckpoint)load readWitness:(SAOReadWeaponWitness)readWitness
    verifyCheckpoint:(SAOVerifyWeaponCheckpoint)verify completion:(SAOReply)completion {
 if(!completion)return;
 if(!NSThread.isMainThread||_busy||!client||!readCheckpoint||!load||!readWitness||!verify){completion(nil,pending());return;}
 _busy=YES;__block BOOL finished=NO;
 SAOReply finish=^(NSDictionary *reply,NSError *error){if(finished)return;finished=YES;self->_busy=NO;completion(reply,error);};
 NSDictionary *owner=[[client existingPublicOwner:nil]copy];
 BOOL(^current)(void)=^BOOL{return NSThread.isMainThread&&owner&&[[client existingPublicOwner:nil]isEqual:owner];};
 [client recoverWeaponScoutWithCompletion:^(NSDictionary *reply,NSError *error){
  @try{try{
   if(error||!current()){finish(nil,error?:pending());return;}
   if([reply[@"rotation_ended"]isEqual:@YES]){finish(reply,nil);return;}
   NSDictionary *transaction=reply[@"transaction"],*request=transaction[@"request"],*profile=reply[@"current_profile"];
   NSDictionary *expected=SAOWeaponScoutExpectedWitness(request,transaction[@"receipt"],owner[@"player_id"]);
   if(![transaction[@"owner"]isEqual:owner[@"player_id"]]||!expected||!profile)throw std::invalid_argument("Invalid pending weapon receipt");
   NSDictionary *base=readCheckpoint(),*observed=SAOWeaponScoutWitness(base);
   NSMutableDictionary *initial=[expected mutableCopy];initial[@"wallet"]=request[@"expected_balance"];initial[@"equipment"]=request[@"equipment"];
   NSString *phase=transaction[@"phase"],*key=request[@"request_key"];
   BOOL before=[observed isEqual:initial];
   if(before?![@[@"RECEIPT",@"APPLYING"]containsObject:phase]:
      (![@[@"APPLYING",@"CHECKPOINTED"]containsObject:phase]||![observed isEqual:expected]))throw std::invalid_argument("Weapon checkpoint changed");
   void(^restore)(NSDictionary *)=^(NSDictionary *prepared){
    @try{try{
     // Re-read the full durable snapshot after the async intent write. A
     // changed checkpoint must not be hidden by projection of an older copy.
     if(!current()||![readCheckpoint()isEqual:base]){finish(nil,pending());return;}
     NSDictionary *projected=SAOWeaponScoutProjectCheckpoint(base,prepared);
     NSDictionary *binding=load(projected,prepared,profile);
     if(!binding||!current()||![readWitness()isEqual:expected]||!verify(expected,profile)){
      finish(nil,pending());return;
     }
     [client checkpointWeaponScout:key witness:expected completion:^(NSDictionary *saved,NSError *saveError){
      @try{try{
       if(saveError||!current()||![readWitness()isEqual:expected]||!verify(expected,profile)){finish(nil,saveError?:pending());return;}
       [client acknowledgeWeaponScout:key witness:expected completion:^(NSDictionary *ack,NSError *ackError){
        if(ackError||!current()){finish(nil,ackError?:pending());return;}
        finish(binding,nil);
       }];
      }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
     }];
    }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
   };
   if(!before){restore(transaction);return;}
   [client beginWeaponScoutApplication:key witness:initial completion:^(NSDictionary *saved,NSError *saveError){
    if(saveError||!current()){finish(nil,saveError?:pending());return;}
    NSMutableDictionary *prepared=[transaction mutableCopy];prepared[@"phase"]=@"APPLYING";restore(prepared);
   }];
  }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
 }];
}
@end
