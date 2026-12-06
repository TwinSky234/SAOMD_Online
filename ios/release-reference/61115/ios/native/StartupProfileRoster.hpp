#pragma once
#include "ScoutRoster.hpp"
#include <unordered_map>
namespace saomd {
// An original full-profile refresh creates new model objects. Pointer identity
// may change, but the existing account's character identities/levels may not.
inline bool startupProfileRosterPreserved(const std::vector<ScoutRosterRow> &before,const std::vector<ScoutRosterRow> &after){
 if(before.empty()||before.size()!=after.size()||before.size()>10000)return false;
 std::unordered_map<std::uint32_t,const ScoutRosterRow *> next;
 std::unordered_set<std::uint32_t> seen;
 for(const auto &row:after)if(!row.id||!next.emplace(row.id,&row).second)return false;
 for(const auto &old:before){
  if(!seen.insert(old.id).second)return false;
  auto at=next.find(old.id);if(at==next.end())return false;
  const auto &row=*at->second;
  if(row.master!=old.master||row.owner!=old.owner||row.level!=old.level)return false;
 }
 return true;
}
}
