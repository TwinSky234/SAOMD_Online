#import "../backend/SAOCoopContract.h"
#import "../backend/SAOCoopAbandon.h"
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;static void require(BOOL n){if(!n)abort();++checks;}
int main(){@autoreleasepool{
  NSString *session=@"11111111-1111-4111-8111-111111111111";
  NSDictionary *search=@{@"protocol":@1,@"client_build":@555,@"action":@"search",@"session_id":session,@"quest_id":@0};
  NSDictionary *reply=@{@"version":@1,@"build":@555,@"scope":@"development-quest-party-directory",@"battle_validated":@NO,@"rewards_enabled":@NO,@"parties":@[],@"reservation":@NO};
  require(SAOValidCoopRequest(search));require(SAOValidCoopReply(reply,search));
  for(NSDictionary *change in @[@{@"formation_id":@1},@{@"session_id":@"stale"},@{@"protocol":@YES},@{@"quest_id":@(-1)},@{@"client_build":@609}]){
    NSMutableDictionary *bad=[search mutableCopy];[bad addEntriesFromDictionary:change];require(!SAOValidCoopRequest(bad));}
  for(NSDictionary *change in @[@{@"battle_validated":@YES},@{@"rewards_enabled":@YES},@{@"reservation":@YES},@{@"parties":@[@{}]}]){
    NSMutableDictionary *bad=[reply mutableCopy];[bad addEntriesFromDictionary:change];require(!SAOValidCoopReply(bad,search));}
  NSDictionary *party=@{@"room_number":@"43463",@"room_key":@"43463",@"party_id":@43463,@"host_user_id":@"100000001",@"quest_id":@1001,@"difficulty":@2,
    @"native_difficulty":@3,@"members":@1,@"max_players":@3,@"host_name":@"Host",@"namespace":@"saomd-p44869-private-dev-v1",@"region":@"asia",@"expires_at":@"2099-01-01T00:00:00Z",
    @"battle_validated":@NO,@"rewards_enabled":@NO};
  NSMutableDictionary *list=[reply mutableCopy];list[@"parties"]=@[party];require(SAOValidCoopReply(list,search));
  list[@"parties"]=@[party,party];require(!SAOValidCoopReply(list,search));
  NSMutableDictionary *publish=[search mutableCopy];publish[@"action"]=@"publish";publish[@"room_number"]=@"43463";publish[@"quest_id"]=@1001;publish[@"difficulty"]=@2;publish[@"native_difficulty"]=@3;
  NSMutableDictionary *published=[reply mutableCopy];[published removeObjectForKey:@"parties"];published[@"party"]=party;
  require(SAOValidCoopRequest(publish));require(SAOValidCoopReply(published,publish));publish[@"room_number"]=@"43464";require(!SAOValidCoopReply(published,publish));
  NSDictionary *owner=@{@"player_id":session,@"player_code":@"SAO-AAAAAAAAAAAAAAAAAAAA"};
  NSDictionary *identity=@{@"version":@1,@"build":@555,@"scope":@"registered-multiplayer-identity",@"complete":@YES,@"player_id":session,@"player_code":owner[@"player_code"],@"native_user_id":@"100000001"};
  require(SAOValidMultiplayerIdentity(identity,owner));
  require(SAOMultiplayerWireUserID(identity,owner)==100000001);
  require(SAOMultiplayerWireUserID(identity,@{@"player_id":@"foreign"})==0);
  NSMutableDictionary *upper=[identity mutableCopy];upper[@"native_user_id"]=@"2147483647";require(SAOMultiplayerWireUserID(upper,owner)==INT32_MAX);
  upper[@"native_user_id"]=@"2147483648";require(SAOMultiplayerWireUserID(upper,owner)==0);
  upper[@"native_user_id"]=@100000001;require(SAOMultiplayerWireUserID(upper,owner)==0);
  NSMutableDictionary *bad=[identity mutableCopy];bad[@"native_user_id"]=@"0";require(!SAOValidMultiplayerIdentity(bad,owner));
  bad=[identity mutableCopy];bad[@"player_id"]=@"22222222-2222-4222-8222-222222222222";require(!SAOValidMultiplayerIdentity(bad,owner));
  publish[@"room_number"]=@"43463";
  NSDictionary *close=SAOCoopAbandonRequest(publish,published,identity,owner,owner);
  require(SAOValidCoopRequest(close)&&[close[@"action"]isEqual:@"close"]&&[close[@"session_id"]isEqual:session]&&[close[@"room_number"]isEqual:@"43463"]);
  require(!SAOCoopAbandonRequest(publish,published,identity,owner,@{@"player_id":@"other"}));
  require(!SAOCoopAbandonRequest(publish,published,bad,owner,owner));
  NSMutableDictionary *foreign=[party mutableCopy];foreign[@"host_user_id"]=@"100000002";
  NSMutableDictionary *foreignReply=[published mutableCopy];foreignReply[@"party"]=foreign;
  require(!SAOCoopAbandonRequest(publish,foreignReply,identity,owner,owner));
  NSDictionary *join=@{@"protocol":@1,@"client_build":@555,@"action":@"join",@"session_id":session,@"room_number":@"43463"};
  NSMutableDictionary *reserved=[published mutableCopy];reserved[@"reservation"]=@YES;
  NSDictionary *leave=SAOCoopAbandonRequest(join,reserved,identity,owner,owner);
  require(SAOValidCoopRequest(leave)&&[leave[@"action"]isEqual:@"leave"]&&[leave[@"session_id"]isEqual:session]);
  require(!SAOCoopAbandonRequest(join,published,identity,owner,owner));
  require(!SAOCoopAbandonRequest(search,reply,identity,owner,owner));
  NSMutableDictionary *different=[join mutableCopy];different[@"room_number"]=@"43464";
  require(!SAOCoopAbandonRequest(different,reserved,identity,owner,owner));
  printf("PASS: %u registered co-op identity, exact-route and room-isolation assertions.\n",checks);
}return 0;}
