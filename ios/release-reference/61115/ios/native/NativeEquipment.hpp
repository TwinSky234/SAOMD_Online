#pragma once
#include "ScoutRoster.hpp"
#include <array>
#include <algorithm>
#include <unordered_map>
namespace saomd {
struct NativeEquipmentAssignment {std::uint32_t character;std::array<std::uint32_t,3> equipment;};
struct NativeEquipmentRecord {std::uint32_t id,master,level;bool favorite;};
struct NativeEquipmentState {std::uint64_t owner;std::vector<std::uint32_t> owned;std::vector<NativeEquipmentAssignment> assignments;std::vector<NativeEquipmentRecord> records;};
inline bool equipmentPreservedByCharacterScout(const NativeEquipmentState &before,const NativeEquipmentState &after){
 if(before.owner!=after.owner||before.owned!=after.owned||before.records.size()!=after.records.size())return false;
 for(std::size_t i=0;i<before.records.size();++i){const auto &a=before.records[i],&b=after.records[i];
  if(a.id!=b.id||a.master!=b.master||a.level!=b.level||a.favorite!=b.favorite)return false;}
 std::unordered_map<std::uint32_t,std::array<std::uint32_t,3>> expected;
 for(const auto &a:before.assignments)if(!expected.emplace(a.character,a.equipment).second)return false;
 std::unordered_set<std::uint32_t> seen;
 for(const auto &a:after.assignments){if(!seen.insert(a.character).second)return false;auto old=expected.find(a.character);
  if(old!=expected.end()){if(old->second!=a.equipment)return false;expected.erase(old);}
  else if(a.equipment!=std::array<std::uint32_t,3>{})return false;
 }
 return expected.empty();
}
// Read-only build609 layout. Original lookup406910 scans GameApi+188 and
// compares UserEquipment+8. Setter230dec writes character+300's uint32 IDs and
// character+318's matching object pointers. Neither setter is called here.
inline NativeEquipmentState readNativeEquipment(const void *api,const std::vector<ScoutRosterRow> &roster){
  if(!api||roster.empty())throw std::invalid_argument("Native equipment context unavailable");
  NativeEquipmentState state{scoutRead<std::uint64_t>(api,0x80),{}, {}};
  std::unordered_map<std::uint32_t,const void *> owned;std::unordered_set<const void *> objects;
  auto vector=[&](const void *object,std::size_t offset,std::size_t stride,std::size_t bound){
    auto b=scoutRead<std::uintptr_t>(object,offset),e=scoutRead<std::uintptr_t>(object,offset+8),c=scoutRead<std::uintptr_t>(object,offset+16);
    if(!b&&!e&&!c)return std::array<std::uintptr_t,2>{0,0};
    if(!b||e<b||c<e||b%stride||e%stride||c%stride||(e-b)/stride>bound)throw std::invalid_argument("Invalid native equipment vector");
    return std::array<std::uintptr_t,2>{b,e};
  };
  auto registry=vector(api,0x188,8,10000);
  for(auto at=registry[0];at<registry[1];at+=8){
    auto object=scoutRead<const void *>(reinterpret_cast<const void *>(at),0);
    if(!object||reinterpret_cast<std::uintptr_t>(object)%8||!objects.insert(object).second)throw std::invalid_argument("Invalid equipment object");
    auto id=scoutRead<std::uint32_t>(object,8);
    if(!id||id>INT32_MAX||!owned.emplace(id,object).second)throw std::invalid_argument("Duplicate native equipment identity");
    // Original ValueMap decoder6d9db0 reads all four persistent server fields.
    // These metadata fields are plain; only derived stats at+18 are protected.
    auto master=scoutRead<std::uint32_t>(object,0x10);auto level=scoutRead<std::int32_t>(object,0xc);
    auto favorite=scoutRead<std::uint8_t>(object,0x1a8);
    if(!master||master>INT32_MAX||level<1||level>1000||favorite>1)throw std::invalid_argument("Invalid native equipment metadata");
    state.owned.push_back(id);
    state.records.push_back({id,master,static_cast<std::uint32_t>(level),favorite!=0});
  }
  std::unordered_set<std::uint32_t> characters;
  for(const auto &row:roster){
    if(row.owner!=state.owner||!row.id||!row.object||reinterpret_cast<std::uintptr_t>(row.object)%8||
       scoutRead<std::uint32_t>(row.object,0x10)!=row.id||scoutRead<std::uint64_t>(row.object,0x68)!=state.owner||!characters.insert(row.id).second)
      throw std::invalid_argument("Native equipment character owner mismatch");
    auto ids=vector(row.object,0x300,4,3),pointers=vector(row.object,0x318,8,3);
    if(ids[1]-ids[0]!=12||pointers[1]-pointers[0]!=24)throw std::invalid_argument("Native equipment slots not initialized");
    NativeEquipmentAssignment assignment{row.id,{}};
    for(std::size_t i=0;i<3;++i){
      auto id=scoutRead<std::uint32_t>(reinterpret_cast<const void *>(ids[0]),i*4);
      auto object=scoutRead<const void *>(reinterpret_cast<const void *>(pointers[0]),i*8);
      if((!id&&object)||(id&&(!owned.count(id)||owned.at(id)!=object)))throw std::invalid_argument("Native equipment ID/object mismatch");
      assignment.equipment[i]=id;
    }
    state.assignments.push_back(assignment);
  }
  std::sort(state.owned.begin(),state.owned.end());
  std::sort(state.records.begin(),state.records.end(),[](const auto &a,const auto &b){return a.id<b.id;});
  std::sort(state.assignments.begin(),state.assignments.end(),[](const auto &a,const auto &b){return a.character<b.character;});return state;
}
}
