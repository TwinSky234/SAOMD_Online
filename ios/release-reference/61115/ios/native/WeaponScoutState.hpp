#pragma once
#include "NativeEquipment.hpp"
#include <map>
namespace saomd {
// A receipt may append distinct equipment instances. It cannot equip them,
// replace an old instance, change favourites/levels, or collapse duplicates.
inline bool weaponScoutReadback(const NativeEquipmentState &before,const NativeEquipmentState &after,
                                const std::vector<NativeEquipmentRecord> &granted){
 if(!before.owner||before.owner!=after.owner||(granted.size()!=1&&granted.size()!=11)||
    before.assignments.size()!=after.assignments.size())return false;
 for(std::size_t i=0;i<before.assignments.size();++i){const auto &a=before.assignments[i],&b=after.assignments[i];
  if(a.character!=b.character||a.equipment!=b.equipment)return false;}
 auto records=[](const NativeEquipmentState &s,std::map<std::uint32_t,NativeEquipmentRecord> &out){
  std::vector<std::uint32_t> ids;
  for(auto r:s.records){if(!r.id||!r.master||!r.level||!out.emplace(r.id,r).second)return false;ids.push_back(r.id);}
  std::sort(ids.begin(),ids.end());return ids==s.owned;
 };
 std::map<std::uint32_t,NativeEquipmentRecord> expected,actual;
 if(!records(before,expected)||!records(after,actual))return false;
 for(auto r:granted)if(!r.id||r.id>INT32_MAX||!r.master||r.level!=1||r.favorite||!expected.emplace(r.id,r).second)return false;
 if(actual.size()!=expected.size())return false;
 for(auto pair:expected){auto it=actual.find(pair.first);if(it==actual.end())return false;auto a=pair.second,b=it->second;
  if(a.master!=b.master||a.level!=b.level||a.favorite!=b.favorite)return false;}
 return true;
}
}
