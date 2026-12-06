#include "PhotonOwnership.hpp"
#include "ScoutDrawData.hpp"
bool SAOPhotonOwnedRoster(NSDictionary *profile,NSArray *mapping,NSDictionary *owner,
    std::uint64_t nativeOwner,std::uint32_t wireOwner,const std::vector<saomd::ScoutRosterRow> &roster) noexcept {
  try{
    if(wireOwner<100000000||wireOwner>INT32_MAX||nativeOwner!=wireOwner||roster.empty()||roster.size()>10000||
       ![profile isKindOfClass:NSDictionary.class]||![profile[@"player"]isKindOfClass:NSDictionary.class]||
       ![owner isKindOfClass:NSDictionary.class]||![mapping isKindOfClass:NSArray.class]||
       ![profile[@"player"][@"id"]isEqual:owner[@"player_id"]]||![profile[@"player"][@"player_code"]isEqual:owner[@"player_code"]]||
       ![SAOScoutNativeMapping(mapping,profile)isEqual:mapping]||roster.size()!=mapping.count||roster.size()!=[profile[@"inventory"]count])return false;
    std::unordered_set<std::uint32_t> ids,masters;
    for(const auto &character:roster){
      if(character.owner!=nativeOwner||!character.id||!character.master||!ids.insert(character.id).second||!masters.insert(character.master).second)return false;
      NSDictionary *mapped=nil,*owned=nil;
      for(NSDictionary *row in mapping)if([row[@"character_id"]unsignedIntValue]==character.master)mapped=row;
      for(NSDictionary *row in profile[@"inventory"])if([row[@"character_id"]unsignedIntValue]==character.master)owned=row;
      if(!mapped||!owned||character.id!=[mapped[@"native_user_id"]unsignedIntValue]||character.level!=[owned[@"level"]unsignedIntValue])return false;
    }
    return true;
  }catch(...){return false;}
}
bool SAORefreshPhotonOwnedRoster(NSDictionary *profile,NSArray *mapping,NSDictionary *owner,
    std::uint64_t nativeOwner,std::uint32_t wireOwner,const std::vector<saomd::ScoutRosterRow> &roster,
    std::unordered_map<std::uint32_t,std::uint32_t> &current) noexcept {
  try{
    if(current.empty()||!SAOPhotonOwnedRoster(profile,mapping,owner,nativeOwner,wireOwner,roster))return false;
    std::unordered_map<std::uint32_t,std::uint32_t> next;
    for(const auto &row:roster)next.emplace(row.master,row.id);
    for(const auto &old:current){auto at=next.find(old.first);if(at==next.end()||at->second!=old.second)return false;}
    current.swap(next);return true;
  }catch(...){return false;}
}
