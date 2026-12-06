#pragma once
#include "ScoutRoster.hpp"
#include <algorithm>
#include <utility>
namespace saomd {
struct NativeTitleRow {std::uint32_t id,master,slot;std::int32_t received;std::vector<std::uint32_t> parties;};
// UserTitle ctor198230:128B; original title decode/claim consumers store IDs
// in two distinct protected uint32 cells. Reading never invokes their setters.
inline std::vector<NativeTitleRow> readNativeTitles(const void *api,ScoutMasterGetter number){
 if(!api||!number)throw std::invalid_argument("Title context unavailable");
 auto begin=scoutRead<std::uintptr_t>(api,0x1a8),end=scoutRead<std::uintptr_t>(api,0x1b0),capacity=scoutRead<std::uintptr_t>(api,0x1b8);
 if(!begin&&!end&&!capacity)return {};
 if(!begin||begin%8||end%8||capacity%8||end<begin||capacity<end||(end-begin)/8>10000)throw std::invalid_argument("Invalid title vector");
 std::vector<NativeTitleRow> out;std::unordered_set<std::uint32_t> ids;
 for(auto at=begin;at<end;at+=8){auto object=scoutRead<const void *>(reinterpret_cast<const void *>(at),0);
  if(!object||reinterpret_cast<std::uintptr_t>(object)%8)throw std::invalid_argument("Invalid title object");
  auto bytes=static_cast<const unsigned char *>(object);
  NativeTitleRow row{number(bytes+0x10),number(bytes+0x38),scoutRead<std::uint32_t>(object,0x64),scoutRead<std::int32_t>(object,0x60),{}};
  if(!row.id||!row.master||!ids.insert(row.id).second)throw std::invalid_argument("Duplicate/invalid title identity");
  auto first=scoutRead<std::uintptr_t>(object,0x68),last=scoutRead<std::uintptr_t>(object,0x70),cap=scoutRead<std::uintptr_t>(object,0x78);
  if((!first&&(last||cap))||(first&&(first%4||last%4||cap%4||last<first||cap<last))||(last-first)/4>128)throw std::invalid_argument("Invalid title party IDs");
  for(auto p=first;p<last;p+=4)row.parties.push_back(scoutRead<std::uint32_t>(reinterpret_cast<const void *>(p),0));
  if(number(bytes+0x10)!=row.id||number(bytes+0x38)!=row.master)throw std::invalid_argument("Title changed");
  out.push_back(std::move(row));
 }
 std::sort(out.begin(),out.end(),[](const auto &a,const auto &b){return a.id<b.id;});return out;
}
inline void normalizeNativeDisplayTitleSlots(const void *api,std::uint32_t selected,ScoutMasterGetter number){
 const auto titles=readNativeTitles(api,number);
 if(selected&&std::none_of(titles.begin(),titles.end(),[selected](const auto &title){return title.id==selected;}))
  throw std::invalid_argument("Display title is unavailable");
 const auto first=scoutRead<std::uintptr_t>(api,0x1a8),last=scoutRead<std::uintptr_t>(api,0x1b0);
 for(auto at=first;at<last;at+=sizeof(void *)){
  auto title=scoutRead<unsigned char *>(reinterpret_cast<const void *>(at),0);
  if(scoutRead<std::uint32_t>(title,0x64)==1&&number(title+0x10)!=selected){
   const std::uint32_t clear=0;
   std::memcpy(title+0x64,&clear,sizeof(clear));
  }
 }
}
struct NativeMissionStatus {std::uint32_t id,status;};
inline std::vector<NativeMissionStatus> readNativeMissionStatuses(const void *api,bool daily){
 if(!api)throw std::invalid_argument("Mission context unavailable");auto offset=daily?0x3a8:0x390;
 auto begin=scoutRead<std::uintptr_t>(api,offset),end=scoutRead<std::uintptr_t>(api,offset+8),cap=scoutRead<std::uintptr_t>(api,offset+16);
 if(!begin&&!end&&!cap)return {};
 if(!begin||begin%8||end%8||cap%8||end<begin||cap<end||(end-begin)/8>10000)throw std::invalid_argument("Invalid mission status vector");
 std::vector<NativeMissionStatus> out;std::unordered_set<std::uint32_t> ids;
 for(auto at=begin;at<end;at+=8){auto p=scoutRead<const void *>(reinterpret_cast<const void *>(at),0);if(!p||reinterpret_cast<std::uintptr_t>(p)%4)throw std::invalid_argument("Invalid mission status");
  NativeMissionStatus row{scoutRead<std::uint32_t>(p,0),scoutRead<std::uint32_t>(p,4)};if(!row.id||!ids.insert(row.id).second)throw std::invalid_argument("Duplicate mission status");out.push_back(row);}
 std::sort(out.begin(),out.end(),[](const auto &a,const auto &b){return a.id<b.id;});return out;
}
}
