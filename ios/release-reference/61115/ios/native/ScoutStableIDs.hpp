#pragma once
#include <algorithm>
#include <cstdint>
#include <stdexcept>
#include <unordered_map>
#include <unordered_set>
#include <vector>
namespace saomd {
struct ScoutOwnedID {std::uint32_t master,backend;};
struct ScoutNativeID {std::uint32_t master,backend,native;};
// Allocate only missing local character IDs. Existing ownership and IDs must
// survive a draw; sorting new masters makes recovery independent of HTTP order.
// This computes a proposal. The native journal must save it BEFORE delivery.
inline std::vector<ScoutNativeID> scoutStableIDs(const std::vector<ScoutNativeID>&before,
                                               std::vector<ScoutOwnedID> after) {
  auto valid=[](std::uint32_t n){return n&&n<=INT32_MAX;};
  if(before.size()>10000||after.empty()||after.size()>10000)
    throw std::invalid_argument("Scout ownership bounds");
  std::unordered_map<std::uint32_t,ScoutNativeID> old;
  std::unordered_set<std::uint32_t> backend,native,masters;
  for(auto r:before){
    if(!valid(r.master)||!valid(r.backend)||!valid(r.native)||!old.emplace(r.master,r).second||
       !backend.insert(r.backend).second||!native.insert(r.native).second)
      throw std::invalid_argument("Scout previous mapping");
  }
  backend.clear();
  for(auto r:after){
    if(!valid(r.master)||!valid(r.backend)||!masters.insert(r.master).second||!backend.insert(r.backend).second)
      throw std::invalid_argument("Scout refreshed ownership");
    auto i=old.find(r.master);
    if(i!=old.end()&&i->second.backend!=r.backend)throw std::invalid_argument("Scout ownership changed");
  }
  for(auto r:before)if(!masters.count(r.master))throw std::invalid_argument("Scout removed character");
  std::sort(after.begin(),after.end(),[](auto a,auto b){return a.master<b.master;});
  std::vector<ScoutNativeID> result;std::uint32_t next=1;
  for(auto r:after){
    auto i=old.find(r.master);
    if(i!=old.end()){result.push_back(i->second);continue;}
    while(native.count(next))++next; // <=10000 occupied IDs; no uint32 overflow.
    result.push_back({r.master,r.backend,next});native.insert(next++);
  }
  return result;
}
}
