#include "ScoutDrawData.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
// Receipt-only adapter: no network request, charge, grant or journal ack here.
// Driver activation additionally needs durable draw replay and a verified
// original roster hydration/readback path. Unfinished pieces remain disabled.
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
    if(!api||![selection[@"client_id"] isEqual:@(banner)])return false;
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
    auto native=saomd::nativeJSONMap(body);
    return reply.deliver(native.asMap(),reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c));
  }catch(...){return false;}
}
