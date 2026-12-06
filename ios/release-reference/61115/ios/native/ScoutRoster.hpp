// Read-only build609 GameApi roster witness. Uses the original protected-value
// getters; encrypted master/level storage must never be read as plain integers.
#pragma once
#include <cstdint>
#include <cstring>
#include <vector>
#include <unordered_set>
#include <stdexcept>
namespace saomd {
struct ScoutRosterRow {
  const void *object;
  std::uint32_t id,master,level;
  std::uint64_t owner;
};
struct ScoutItemRow {std::uint32_t master,amount;};
using ScoutMasterGetter=std::uint32_t(*)(const void *);
using ScoutLevelGetter=std::int32_t(*)(const void *);
template<class T> inline T scoutRead(const void *p,std::size_t offset){
  T v;std::memcpy(&v,static_cast<const unsigned char *>(p)+offset,sizeof(v));return v;
}
// Original Scout consumer uses GameApi's item vector at0xc8. Each UserItem has
// its master ID at0 and a protected signed quantity at8, read through cc74.
inline std::vector<ScoutItemRow> readScoutItems(const void *api,ScoutLevelGetter amount,bool keepZero=false){
  if(!api||!amount)throw std::invalid_argument("Item reader unavailable");
  auto begin=scoutRead<std::uintptr_t>(api,0xc8),end=scoutRead<std::uintptr_t>(api,0xd0),capacity=scoutRead<std::uintptr_t>(api,0xd8);
  if(!begin&&!end&&!capacity)return {};
  if(!begin||end<begin||capacity<end||begin%8||end%8||capacity%8||(end-begin)/8>10000)
    throw std::invalid_argument("Item vector unavailable");
  std::unordered_set<std::uint32_t> seen;std::vector<ScoutItemRow> out;
  for(auto at=begin;at<end;at+=8){
    auto object=scoutRead<const void *>(reinterpret_cast<void *>(at),0);
    if(!object||reinterpret_cast<std::uintptr_t>(object)%8)throw std::invalid_argument("Invalid item object");
    auto id=scoutRead<std::uint32_t>(object,0);auto quantity=amount(static_cast<const unsigned char *>(object)+8);
    if(!id||id>INT32_MAX||quantity<0||!seen.insert(id).second)throw std::invalid_argument("Invalid item identity/quantity");
    // Missing and zero-quantity objects represent the same reward balance;
    // preservation explicitly retains zero objects rather than dropping IDs.
    if(quantity||keepZero)out.push_back({id,static_cast<std::uint32_t>(quantity)});
  }
  return out;
}
inline std::vector<ScoutRosterRow> readScoutRoster(const void *api,
    ScoutMasterGetter master,ScoutLevelGetter level){
  if(!api||!master||!level)throw std::invalid_argument("Roster reader unavailable");
  auto begin=scoutRead<std::uintptr_t>(api,0xe0),end=scoutRead<std::uintptr_t>(api,0xe8),capacity=scoutRead<std::uintptr_t>(api,0xf0);
  if(!begin||end<begin||capacity<end||begin%8||end%8||capacity%8||
      (end-begin)/8>10000||end==begin)throw std::invalid_argument("Roster vector unavailable");
  const auto owner=scoutRead<std::uint64_t>(api,0x80);
  std::vector<ScoutRosterRow> out;std::unordered_set<std::uint32_t> ids,masters;
  std::unordered_set<const void *> objects;
  for(auto at=begin;at<end;at+=8){
    auto object=scoutRead<const void *>(reinterpret_cast<void *>(at),0);
    if(!object||reinterpret_cast<std::uintptr_t>(object)%8||!objects.insert(object).second)
      throw std::invalid_argument("Invalid roster object");
    ScoutRosterRow row{object,scoutRead<std::uint32_t>(object,0x10),
      master(static_cast<const unsigned char *>(object)+0x18),0,scoutRead<std::uint64_t>(object,0x68)};
    auto lv=level(static_cast<const unsigned char *>(object)+0x70);
    if(!row.id||row.id>INT32_MAX||!row.master||row.master>INT32_MAX||lv<1||lv>1000||row.owner!=owner||
        !ids.insert(row.id).second||!masters.insert(row.master).second)
      throw std::invalid_argument("Roster identity mismatch");
    row.level=static_cast<std::uint32_t>(lv);out.push_back(row);
  }
  return out;
}
// Existing objects retain their address, owner, ID, master and level. This is
// checked after the synchronous original Scout consumer, before any journal ack.
inline bool scoutRosterPreserved(const std::vector<ScoutRosterRow> &before,
    const std::vector<ScoutRosterRow> &after){
  for(const auto &old:before){bool found=false;
    for(const auto &now:after)if(old.id==now.id){
      if(found||old.object!=now.object||old.master!=now.master||old.level!=now.level||old.owner!=now.owner)return false;
      found=true;
    }
    if(!found)return false;
  }
  return true;
}
}
