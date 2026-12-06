#include "../native/PhotonOwnership.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
int main(){@autoreleasepool{
  NSString *uuid=@"11111111-1111-4111-8111-111111111111",*code=@"SAO-0123456789ABCDEF0123";
  NSDictionary *owner=@{@"player_id":uuid,@"player_code":code};
  NSArray *mapping=@[@{@"character_id":@11001,@"backend_owned_id":@112,@"native_user_id":@8},
    @{@"character_id":@35001,@"backend_owned_id":@111,@"native_user_id":@7}];
  NSDictionary *profile=@{@"version":@1,@"build":@555,@"scope":@"registered-owned-profile",@"complete":@YES,@"formation_revision":@1,
    @"player":@{@"id":uuid,@"player_code":code,@"diamonds":@17},@"favorite_character_id":@11001,
    @"party":@[@{@"slot":@1,@"character_id":@11001,@"backend_owned_id":@112}],
    @"inventory":@[@{@"character_id":@11001,@"backend_owned_id":@112,@"copies":@1,@"level":@4,@"rarity":@1},
      @{@"character_id":@35001,@"backend_owned_id":@111,@"copies":@1,@"level":@1,@"rarity":@5}]};
  std::vector<saomd::ScoutRosterRow> roster{{nullptr,8,11001,4,123456789},{nullptr,7,35001,1,123456789}};
  auto valid=[&](NSDictionary *p,NSArray *m,const std::vector<saomd::ScoutRosterRow> &r,std::uint64_t local=123456789){
    return SAOPhotonOwnedRoster(p,m,owner,local,123456789,r);
  };
  auto before=[NSJSONSerialization dataWithJSONObject:profile options:NSJSONWritingSortedKeys error:nil];
  require(valid(profile,mapping,roster));require(!valid(profile,mapping,roster,1));require(!valid(profile,mapping,{}));
  auto wrong=roster;wrong[0].owner=1;require(!valid(profile,mapping,wrong));
  wrong=roster;wrong[0].level++;require(!valid(profile,mapping,wrong));
  wrong=roster;wrong[0].id=112;require(!valid(profile,mapping,wrong)); // Backend IDs are not native IDs.
  wrong=roster;wrong[1]=wrong[0];require(!valid(profile,mapping,wrong));
  wrong=roster;wrong.pop_back();require(!valid(profile,mapping,wrong));
  wrong=roster;wrong.push_back({nullptr,99,12345,1,123456789});require(!valid(profile,mapping,wrong)); // Offline unlocked extras cannot activate.
  NSMutableDictionary *bad=[profile mutableCopy];bad[@"complete"]=@1;require(!valid(bad,mapping,roster));
  bad=[profile mutableCopy];bad[@"build"]=@609;require(!valid(bad,mapping,roster));
  bad=[profile mutableCopy];bad[@"player"]=@{@"id":@"22222222-2222-4222-8222-222222222222",@"player_code":code,@"diamonds":@17};require(!valid(bad,mapping,roster));
  bad=[profile mutableCopy];bad[@"player"]=@"wrong shape";require(!valid(bad,mapping,roster));
  require(!valid(profile,@[],roster));require(!valid(profile,@[mapping[1],mapping[0]],roster));
  auto after=[NSJSONSerialization dataWithJSONObject:profile options:NSJSONWritingSortedKeys error:nil];require([before isEqual:after]);
  require(roster[0].id==8&&roster[1].master==35001&&roster[0].owner==123456789);
  std::unordered_map<std::uint32_t,std::uint32_t> ids{{11001,8},{35001,7}};
  const auto originalIDs=ids;
  require(SAORefreshPhotonOwnedRoster(profile,mapping,owner,123456789,123456789,roster,ids)&&ids==originalIDs);
  NSMutableDictionary *expanded=[profile mutableCopy];NSMutableArray *inventory=[profile[@"inventory"]mutableCopy];
  [inventory addObject:@{@"character_id":@45001,@"backend_owned_id":@113,@"copies":@1,@"level":@1,@"rarity":@4}];expanded[@"inventory"]=inventory;
  NSArray *expandedMap=[mapping arrayByAddingObject:@{@"character_id":@45001,@"backend_owned_id":@113,@"native_user_id":@9}];
  auto grown=roster;grown.push_back({nullptr,9,45001,1,123456789});
  require(!SAORefreshPhotonOwnedRoster(expanded,expandedMap,owner,123456789,123456789,roster,ids)&&ids==originalIDs);
  require(SAORefreshPhotonOwnedRoster(expanded,expandedMap,owner,123456789,123456789,grown,ids)&&ids.at(45001)==9&&ids.at(35001)==7);
  const auto expandedIDs=ids;
  require(!SAORefreshPhotonOwnedRoster(profile,mapping,owner,123456789,123456789,roster,ids)&&ids==expandedIDs);
  auto foreign=grown;foreign.back().owner=999999999;
  require(!SAORefreshPhotonOwnedRoster(expanded,expandedMap,owner,123456789,123456789,foreign,ids)&&ids==expandedIDs);
  auto changed=grown;changed[0].id=10;
  NSArray *changedMap=@[@{@"character_id":@11001,@"backend_owned_id":@112,@"native_user_id":@10},mapping[1],expandedMap[2]];
  require(!SAORefreshPhotonOwnedRoster(expanded,changedMap,owner,123456789,123456789,changed,ids)&&ids==expandedIDs);
  require([before isEqual:[NSJSONSerialization dataWithJSONObject:profile options:NSJSONWritingSortedKeys error:nil]]);
  printf("PASS: %u Photon activation ownership, native/wire ID, offline-extra, level and mapping preservation assertions.\n",checks);
}return 0;}
