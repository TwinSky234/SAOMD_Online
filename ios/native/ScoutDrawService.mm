#include "ScoutDrawData.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
namespace {
bool matches(const std::vector<saomd::ScoutRosterRow> &rows,NSArray *mapping,NSDictionary *profile){
  if(![mapping isKindOfClass:NSArray.class]||rows.size()!=mapping.count||rows.size()!=[profile[@"inventory"] count])return false;
  for(const auto &row:rows){bool found=false;
    for(NSDictionary *entry in mapping)if([entry[@"native_user_id"] unsignedIntValue]==row.id){
      if(found||[entry[@"character_id"] unsignedIntValue]!=row.master)return false;found=true;
      bool owned=false;
      for(NSDictionary *item in profile[@"inventory"])if([item[@"character_id"] unsignedIntValue]==row.master){
        if(owned||![item[@"backend_owned_id"] isEqual:entry[@"backend_owned_id"]]||[item[@"level"] unsignedIntValue]!=row.level)return false;
        owned=true;
      }
      if(!owned)return false;
    }
    if(!found)return false;
  }
  return true;
}
}
// Receipt-only adapter: no network request, charge, grant or journal ack here.
// nativeAfter is a proposed stable-ID mapping, NOT proof of hydration. The
// original callback constructs the character; only its readback can confirm it.
// A new-character receipt already applied fails the before-state check. A
// duplicate-only receipt still needs the durable journal's replay decision;
// matching identity/level alone cannot prove duplicate-item delivery.
extern "C" bool sao_deliver_original_scout_draw(const void *container,std::uintptr_t image,
    NSDictionary *receipt,NSDictionary *selection,NSDictionary *before,NSDictionary *after,
    NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  if(!container||!image||!NSThread.isMainThread)return false;
  try{
    saomd::ScoutDrawDelivery reply(container,reinterpret_cast<void *>(image+0x11bad78));
    void *original=nullptr,*api=nullptr;std::uint32_t banner=0;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    std::memcpy(&banner,static_cast<const unsigned char *>(original)+0x14,4);
    if(!api||![selection[@"client_id"] isEqual:@(banner)]||
       reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)return false;
    // The real GameApi consumer dereferences the selected catalogue entry.
    // Delivering before its list has loaded would crash even with valid JSON.
    std::uintptr_t begin=0,end=0;
    std::memcpy(&begin,static_cast<const unsigned char *>(api)+0x340,8);
    std::memcpy(&end,static_cast<const unsigned char *>(api)+0x348,8);
    if(!begin||end<begin||(end-begin)%8||(end-begin)/8>128)return false;
    bool found=false;
    for(auto at=begin;at<end;at+=8){const unsigned char *lottery=nullptr;std::memcpy(&lottery,reinterpret_cast<void *>(at),8);
      if(!lottery)return false;std::uint32_t id=0,type=0;std::memcpy(&id,lottery+0x30,4);std::memcpy(&type,lottery+0x34,4);
      if(id==banner){if(found||type!=2)return false;found=true;}}
    if(!found)return false;
    auto body=SAOScoutDrawData(receipt,selection,before,after,nativeBefore,nativeAfter);
    auto master=reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c);
    auto level=reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74);
    auto oldRoster=saomd::readScoutRoster(api,master,level);
    if(!matches(oldRoster,nativeBefore,before))return false;
    auto native=saomd::nativeJSONMap(body);
    if(!reply.deliver(native.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c)))return false;
    auto newRoster=saomd::readScoutRoster(api,master,level);
    return saomd::scoutRosterPreserved(oldRoster,newRoster)&&matches(newRoster,nativeAfter,after);
  }catch(...){return false;}
}
