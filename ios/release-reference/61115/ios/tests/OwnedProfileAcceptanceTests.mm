#include "../native/OwnedProfileAcceptance.hpp"
#include "../native/OwnedCheckpointIdentity.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool ok){if(!ok){fprintf(stderr,"FAIL owned acceptance %u\n",checks+1);abort();}++checks;}
static NSMutableDictionary *copy(NSDictionary *d){return [NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:d options:0 error:nil]options:NSJSONReadingMutableContainers error:nil];}
int main(){@autoreleasepool{
 NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123",*enrollment=@"22222222-2222-4222-8222-222222222222";
 NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
 NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":uuid,@"player_code":code,@"native_user_id":@"123456789"};
 NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
  @"player":@{@"id":uuid,@"player_code":code,@"display_name":@"Hero",@"rank":@2,@"rank_exp":@3,@"diamonds":@0},
  @"favorite_character_id":@11001,@"inventory":@[@{@"character_id":@11001,@"backend_owned_id":@77,@"copies":@1,@"level":@4,@"rarity":@1}],
  @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@77}]};
 NSDictionary *formation=@{@"native_owner":@"123456789",@"selected_formation":@2,@"formation_digest":@"same-native-digest"};
 NSDictionary *user=@{@"native_owner":@"123456789",@"name":@"Hero",@"rank":@2,@"rank_point":@3};
 NSDictionary *reply=@{@"scope":@"native-owned-startup-activation",@"identity":identity,@"owned_profile":profile,
  @"native_mapping":@[@{@"character_id":@11001,@"backend_owned_id":@77,@"native_user_id":@1}],@"formation":formation,@"native_ownership_bound":@YES,@"numeric_uid_bound":@YES};
 NSDictionary *state=@{@"phase":@"ACCOUNT_BOUND",@"enrollment":enrollment,@"owner":uuid,@"original_registration":owner};
 std::vector<saomd::ScoutRosterRow> roster{{nullptr,1,11001,4,123456789}};
 auto accept=[&](NSDictionary *r,NSDictionary *s,NSDictionary *u,NSDictionary *f){return SAOAcceptNativeProfileBinding(r,owner,s,enrollment,123456789,roster,u,f);};
 require(accept(reply,state,user,formation));
 for(NSString *key in @[@"native_ownership_bound",@"numeric_uid_bound"]){auto bad=copy(reply);bad[key]=@1;require(!accept(bad,state,user,formation));bad[key]=@NO;require(!accept(bad,state,user,formation));}
 auto bad=copy(reply);bad[@"scope"]=@"peer-profile";require(!accept(bad,state,user,formation));
 for(NSString *key in @[@"enrollment",@"owner",@"phase"]){auto s=copy(state);s[key]=@"other";require(!accept(reply,s,user,formation));}
 for(NSString *key in @[@"native_owner",@"name",@"rank",@"rank_point"]){auto u=copy(user);u[key]=@"other";require(!accept(reply,state,u,formation));}
 auto f=copy(formation);f[@"selected_formation"]=@1;require(!accept(reply,state,user,f));
 require(!SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,1,roster,user,formation));
 roster[0].owner=987654321;require(!accept(reply,state,user,formation));roster[0].owner=123456789;
 roster[0].level=5;require(!accept(reply,state,user,formation));roster[0].level=4;
 auto complete=copy(state);complete[@"phase"]=@"COMPLETE";require(accept(reply,complete,user,formation));
 require([identity[@"native_user_id"]isKindOfClass:NSString.class]);
 require(SAOCanCaptureOwnedCheckpoint(reply,owner,true,123456789));
 require(!SAOCanCaptureOwnedCheckpoint(reply,owner,true,1));
 require(!SAOCanCaptureOwnedCheckpoint(reply,owner,false,123456789));
 auto invalidID=copy(reply);invalidID[@"identity"][@"native_user_id"]=@123456789;
 require(!SAOCanCaptureOwnedCheckpoint(invalidID,owner,true,123456789));
 unsigned reason=99;
 require(SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,123456789,roster,user,formation,&reason)&&reason==0);
 auto diagnosticBad=copy(reply);diagnosticBad[@"scope"]=@"foreign";
 require(!SAOAcceptNativeProfileBinding(diagnosticBad,owner,state,enrollment,123456789,roster,user,formation,&reason)&&reason==1);
 auto diagnosticState=copy(state);diagnosticState[@"enrollment"]=@"foreign";
 require(!SAOAcceptNativeProfileBinding(reply,owner,diagnosticState,enrollment,123456789,roster,user,formation,&reason)&&reason==21);
 require(!SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,123456789,roster,nil,formation,&reason)&&reason==31);
 require(!SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,1,roster,user,formation,&reason)&&reason==4);
 unsigned expectedCode=32;
 for(NSString *key in @[@"name",@"rank",@"rank_point"]){auto u=copy(user);u[key]=@"other";
  require(!SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,123456789,roster,u,formation,&reason)&&reason==expectedCode++);}
 require(!SAOAcceptNativeProfileBinding(reply,owner,state,enrollment,123456789,roster,user,f,&reason)&&reason==35);
 printf("PASS: %u adopted native-owner, full roster, saved formation and strict binding proof assertions independent of scene/SDK state.\n",checks);
}return 0;}
