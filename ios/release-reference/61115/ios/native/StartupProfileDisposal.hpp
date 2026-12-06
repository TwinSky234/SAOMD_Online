#pragma once
#include "StartupProfileDelivery.hpp"
#include "ScoutRoster.hpp"
#include <array>
#include <unordered_set>
namespace saomd {
// Refuse disposal if a provider borrowed any already-owned object from GameApi.
// A rejected refresh may never delete a member of the current account instead.
inline bool startupProfilePayloadSeparateFromAPI(const StartupUserAllView &data,const void *api){
 if(!api)return false;
 std::unordered_set<const void *> owned;auto user=scoutRead<const void *>(api,0x60);if(user)owned.insert(user);
 auto collect=[&](const std::uintptr_t *v,bool rejectExisting){
  if(v[1]<v[0]||v[2]<v[1]||v[0]%8||v[1]%8||v[2]%8||(!v[0]&&(v[1]||v[2]))||(v[1]-v[0])/8>10000)return false;
  for(auto at=v[0];at<v[1];at+=8){auto object=scoutRead<const void *>(reinterpret_cast<const void *>(at),0);
   if(object){if(rejectExisting){if(owned.count(object))return false;}else owned.insert(object);}}
  return true;
 };
 for(auto offset:{0xc8,0xe0,0xf8,0x110,0x188,0x1a8}){
  std::uintptr_t v[3];std::memcpy(v,static_cast<const unsigned char *>(api)+offset,24);if(!collect(v,false))return false;
 }
 if(data.user&&owned.count(data.user))return false;
 for(auto v:{data.titles,data.parties,data.extraParties,data.characters,data.equipment,data.items})if(!collect(v,true))return false;
 return true;
}
// Release only rejected ORIGINAL parser pointees, during its synchronous reply.
// The parser itself owns/frees all seven vector buffers after this reply. Never
// call this after GameApi426350 has adopted the payload, even if its scene throws.
struct StartupProfileDisposal {
 using Cleanup=void(*)(void *);
 Cleanup destroyUser,deleteObject,clearParties,clearEquipment,clearItems;
 void operator()(const StartupUserAllView &data)const {
  if(!destroyUser||!deleteObject||!clearParties||!clearEquipment||!clearItems)
   throw std::invalid_argument("Original profile destructors unavailable");
  const std::uintptr_t *vectors[]={data.titles,data.parties,data.extraParties,data.characters,data.equipment,data.items,data.functionLocks};
  std::unordered_set<const void *> objects;
  if(data.user){
   if(reinterpret_cast<std::uintptr_t>(data.user)%8)throw std::invalid_argument("Invalid original profile user");
   objects.insert(data.user);
  }
  // Validate the whole payload before the first destructor. Function locks are
  // uint32 values, not model pointers; do not interpret them as owned objects.
  for(unsigned section=0;section<7;++section){
   auto v=vectors[section];auto stride=section==6?4u:8u;
   if(v[1]<v[0]||v[2]<v[1]||v[0]%stride||v[1]%stride||v[2]%stride||
      (!v[0]&&(v[1]||v[2]))||(v[1]-v[0])/stride>10000)
    throw std::invalid_argument("Invalid original profile allocation");
   if(section==6)continue;
   for(auto at=v[0];at<v[1];at+=8){
    auto object=scoutRead<void *>(reinterpret_cast<const void *>(at),0);
    if(object&&(reinterpret_cast<std::uintptr_t>(object)%8||!objects.insert(object).second))
     throw std::invalid_argument("Aliased original profile object");
    if(object&&(section==0||section==3)){
     auto table=scoutRead<Cleanup *>(object,0);
     if(!table||reinterpret_cast<std::uintptr_t>(table)%8||!table[1])
      throw std::invalid_argument("Original model destructor unavailable");
    }
   }
  }
  // Original cleanup helpers touch only the supplied GameApi vector fields
  // (+b98 for item invalidation). Supply private scratch memory, never live API.
  alignas(8) std::array<unsigned char,0xba0> scratch{};
  std::memcpy(scratch.data()+0xf8,data.parties,24);
  std::memcpy(scratch.data()+0x110,data.extraParties,24);
  std::memcpy(scratch.data()+0x188,data.equipment,24);
  std::memcpy(scratch.data()+0xc8,data.items,24);
  clearParties(scratch.data());clearEquipment(scratch.data());clearItems(scratch.data());
  for(auto v:{data.titles,data.characters})for(auto at=v[0];at<v[1];at+=8){
   auto object=scoutRead<void *>(reinterpret_cast<const void *>(at),0);
   if(object){auto table=scoutRead<Cleanup *>(object,0);table[1](object);}
  }
  if(data.user){destroyUser(data.user);deleteObject(data.user);}
 }
};
// Caller must already have verified the pinned build609 image. These are the
// same UserInfo destructor/delete and vector cleaners used by GameApi426350.
inline StartupProfileDisposal originalStartupProfileDisposal(std::uintptr_t image){
 if(!image)throw std::invalid_argument("Original profile image unavailable");
 using F=StartupProfileDisposal::Cleanup;
 return {reinterpret_cast<F>(image+0x41fee0),reinterpret_cast<F>(image+0xdaf3d0),
  reinterpret_cast<F>(image+0x400d04),reinterpret_cast<F>(image+0x400988),reinterpret_cast<F>(image+0x400c9c)};
}
}
