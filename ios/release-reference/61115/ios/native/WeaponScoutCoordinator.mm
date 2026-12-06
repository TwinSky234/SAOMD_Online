#import "WeaponScoutCoordinator.h"
#import "../backend/SAOWeaponScoutJournal.h"
#include <stdexcept>
namespace {
NSError *pending(){return [NSError errorWithDomain:@"org.saomd.weapon-native-delivery" code:1
 userInfo:@{NSLocalizedDescriptionKey:@"Weapon delivery is pending; account and equipment preserved"}];}
NSDictionary *before(NSDictionary *request,NSDictionary *after){NSMutableDictionary *w=[after mutableCopy];
 w[@"wallet"]=request[@"expected_balance"];w[@"equipment"]=request[@"equipment"];return w;}
}
@implementation SAOWeaponScoutCoordinator {BOOL _busy;}
- (void)finishWithClient:(SAOBackendClient *)client readWitness:(SAOReadWeaponWitness)read
    apply:(SAOApplyWeaponReceipt)apply commit:(SAOCommitWeaponProfile)commit completion:(SAOReply)completion {
 if(!completion)return;
 if(!NSThread.isMainThread||_busy||!client||!read||!apply||!commit){completion(nil,pending());return;}
 _busy=YES;__block BOOL finished=NO;
 SAOReply finish=^(NSDictionary *result,NSError *error){if(finished)return;finished=YES;self->_busy=NO;completion(result,error);};
 NSDictionary *owner=[[client existingPublicOwner:nil] copy];
 BOOL(^current)(void)=^BOOL{return NSThread.isMainThread&&owner&&[[client existingPublicOwner:nil] isEqual:owner];};
 [client recoverWeaponScoutWithCompletion:^(NSDictionary *reply,NSError *error){
  @try{try{
   if(error||!current()){finish(nil,error?:pending());return;}
   if([reply[@"pending"] isEqual:@NO]){finish(reply,nil);return;}
   NSDictionary *transaction=reply[@"transaction"],*request=transaction[@"request"],*receipt=transaction[@"receipt"],*profile=reply[@"current_profile"];
   NSString *key=request[@"request_key"],*phase=transaction[@"phase"];
   NSDictionary *expected=SAOWeaponScoutExpectedWitness(request,receipt,owner[@"player_id"]);
   if(![transaction[@"owner"] isEqual:owner[@"player_id"]]||!expected||!profile||!current())throw std::invalid_argument("Weapon owner changed");
   NSDictionary *initial=before(request,expected),*observed=read();
   BOOL needsApply=[observed isEqual:initial];
   if(needsApply?![@[@"RECEIPT",@"APPLYING"] containsObject:phase]:
       (![@[@"APPLYING",@"CHECKPOINTED"] containsObject:phase]||![observed isEqual:expected]))throw std::invalid_argument("Weapon witness changed");
   void(^checkpoint)(BOOL)=^(BOOL invoked){
    @try{try{
     if(!current()||![read() isEqual:expected]||!commit(profile)||!current()||![read() isEqual:expected]){finish(nil,pending());return;}
     [client checkpointWeaponScout:key witness:expected completion:^(NSDictionary *saved,NSError *saveError){
      @try{try{
       if(saveError||!current()||![read() isEqual:expected]){finish(nil,saveError?:pending());return;}
       [client acknowledgeWeaponScout:key witness:expected completion:^(NSDictionary *ack,NSError *ackError){
        if(ackError||!current()){finish(nil,ackError?:pending());return;}
        finish(@{@"acknowledged":@YES,@"native_callback_invoked":@(invoked),@"ui_resume_required":@(!invoked),
          @"request_key":key,@"draw_id":receipt[@"draw_id"],@"transaction":transaction},nil);
       }];
      }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
     }];
    }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
   };
   if(!needsApply){checkpoint(NO);return;}
   [client beginWeaponScoutApplication:key witness:initial completion:^(NSDictionary *saved,NSError *saveError){
    @try{try{
     // Re-read after the asynchronous intent write. A scene, owner, wallet or
     // inventory change in between cannot be papered over by a saved witness.
     if(saveError||!current()||![read() isEqual:initial]||!apply(transaction)||!current()||![read() isEqual:expected]){finish(nil,saveError?:pending());return;}
     checkpoint(YES);
    }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
   }];
  }catch(...){finish(nil,pending());}}@catch(NSException *e){finish(nil,pending());}
 }];
}
@end
