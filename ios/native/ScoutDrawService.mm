#include "ScoutDrawData.hpp"
#include "ScoutDrawDelivery.hpp"
#include "NativeJSON.hpp"
#include "ScoutRoster.hpp"
#include "ScoutDrawService.hpp"
#include "CharacterHydrationState.hpp"
#include "NativeFormationData.hpp"
#include <memory>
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
// Receipt-only adapter: no network request, charge, grant or journal ack here.
// nativeAfter is a proposed stable-ID mapping, NOT proof of hydration. The
// original callback constructs the character; only its readback can confirm it.
// A new-character receipt already applied fails the before-state check. A
// duplicate-only receipt still needs the durable journal's replay decision;
// matching identity/level alone cannot prove duplicate-item delivery.
class CapturedDraw final {
  saomd::ScoutDrawDelivery reply;
public:
  std::uintptr_t image;void *api=nullptr;std::uint32_t banner=0;
  CapturedDraw(const void *container,std::uintptr_t image):reply(container,reinterpret_cast<void *>(image+0x11bad78)),image(image){
    void *original=nullptr;
    std::memcpy(&original,static_cast<const unsigned char *>(container)+24,8);
    std::memcpy(&api,static_cast<const unsigned char *>(original)+8,8);
    std::memcpy(&banner,static_cast<const unsigned char *>(original)+0x14,4);
    if(!api||reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api)throw std::invalid_argument("Scout API owner changed");
  }
  bool deliver(NSDictionary *receipt,NSDictionary *selection,NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter){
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
    NSString *formationBefore=SAONativeFormationWitness(saomd::readNativeFormations(api,oldRoster))[@"formation_digest"];
    if(!formationBefore)return false;
    std::unordered_map<std::uint32_t,saomd::CharacterHydrationState> preserved;
    for(const auto &row:oldRoster)preserved.emplace(row.id,saomd::readCharacterHydrationState(row.object,master));
    auto native=saomd::nativeJSONMap(body);
    // Original result items retain their full ValueMap. Preserve native-only
    // collections for existing characters; the backend's compact owned profile
    // has no authoritative replacement for these upgrade/color/quest records.
    saomd::NativeValueMap root=native.asMap(),data=root.at("data").asMap();
    saomd::NativeValueVector items=data.at("items").asVector();
    for(std::size_t i=0;i<items.size();++i){
      auto id=[body[@"data"][@"items"][i][@"user_data_id"] unsignedIntValue];auto found=preserved.find(id);
      if(found!=preserved.end()){
        auto map=items[i].asMap();for(auto &entry:saomd::characterHydrationOverlay(found->second))map.insert_or_assign(entry.first,std::move(entry.second));
        items[i]=saomd::NativeValue::map(std::move(map));
      }
    }
    data.insert_or_assign("items",saomd::NativeValue::vector(std::move(items)));root.insert_or_assign("data",saomd::NativeValue::map(std::move(data)));
    if(!reply.deliver(root,reinterpret_cast<saomd::ScoutDrawParser>(image+0x5c453c)))return false;
    auto newRoster=saomd::readScoutRoster(api,master,level);
    if(!saomd::scoutRosterPreserved(oldRoster,newRoster)||!matches(newRoster,nativeAfter,after))return false;
    if(![SAONativeFormationWitness(saomd::readNativeFormations(api,newRoster))[@"formation_digest"] isEqual:formationBefore])return false;
    for(const auto &row:newRoster){auto found=preserved.find(row.id);
      if(found!=preserved.end()&&!(saomd::readCharacterHydrationState(row.object,master)==found->second))return false;}
    return true;
  }
};
}
extern "C" void *sao_capture_original_scout_draw(const void *container,std::uintptr_t image) noexcept {
  if(!container||!image||!NSThread.isMainThread)return nullptr;
  try{return new CapturedDraw(container,image);}catch(...){return nullptr;}
}
extern "C" void sao_release_original_scout_draw(void *handle) noexcept {
  if(handle&&NSThread.isMainThread)delete static_cast<CapturedDraw *>(handle);
}
extern "C" bool sao_deliver_captured_scout_draw(void *handle,NSDictionary *receipt,NSDictionary *selection,
    NSDictionary *before,NSDictionary *after,NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  if(!handle||!NSThread.isMainThread)return false;
  try{return static_cast<CapturedDraw *>(handle)->deliver(receipt,selection,before,after,nativeBefore,nativeAfter);}catch(...){return false;}
}
extern "C" NSDictionary *sao_read_captured_scout_witness(void *handle,NSString *formation) noexcept {
  if(!handle||!NSThread.isMainThread||![formation isKindOfClass:NSString.class]||
    [formation rangeOfString:@"^[a-f0-9]{64}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
  try{
    auto &draw=*static_cast<CapturedDraw *>(handle);auto api=draw.api;
    if(reinterpret_cast<void *(*)()>(draw.image+0x3fbe0c)()!=api)return nil;
    auto rows=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(draw.image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(draw.image+0xcc74));
    NSDictionary *actualFormation=SAONativeFormationWitness(saomd::readNativeFormations(api,rows));
    if(![actualFormation[@"formation_digest"] isEqual:formation])return nil;
    auto items=saomd::readScoutItems(api,reinterpret_cast<saomd::ScoutLevelGetter>(draw.image+0xcc74));
    auto wallet=saomd::scoutRead<std::int32_t>(api,0x620);if(wallet<0)return nil;
    NSMutableArray *roster=[NSMutableArray array],*balances=[NSMutableArray array];
    for(const auto &row:rows)[roster addObject:@{@"native_user_id":@(row.id),@"character_id":@(row.master),@"level":@(row.level)}];
    for(const auto &item:items)[balances addObject:@{@"master_item_id":@(item.master),@"amount":@(item.amount)}];
    return @{@"native_owner":[NSString stringWithFormat:@"%llu",static_cast<unsigned long long>(saomd::scoutRead<std::uint64_t>(api,0x80))],
      @"wallet":@(wallet),@"formation_digest":formation,@"roster":roster,@"items":balances};
  }catch(...){return nil;}
}
// Synchronous compatibility entry. Async callers must use the capture API.
extern "C" bool sao_deliver_original_scout_draw(const void *container,std::uintptr_t image,
    NSDictionary *receipt,NSDictionary *selection,NSDictionary *before,NSDictionary *after,
    NSArray *nativeBefore,NSArray *nativeAfter) noexcept {
  std::unique_ptr<CapturedDraw> draw(static_cast<CapturedDraw *>(sao_capture_original_scout_draw(container,image)));
  return draw&&sao_deliver_captured_scout_draw(draw.get(),receipt,selection,before,after,nativeBefore,nativeAfter);
}
extern "C" void sao_resume_captured_scout_draw(void *handle,SAOBackendClient *client,SAOScoutNativeJournal *journal,
    NSArray *mapping,NSString *(^formationRead)(void),SAOReply completion) noexcept {
  if(!NSThread.isMainThread)return; // Caller retains ownership off-thread.
  // Native callback clones may be released by HTTP block cleanup on another
  // queue. Dispatch their actual destruction back to the original render thread.
  std::shared_ptr<void> hold(handle,[](void *p){
    if(NSThread.isMainThread)sao_release_original_scout_draw(p);
    else dispatch_async(dispatch_get_main_queue(),^{sao_release_original_scout_draw(p);});
  });
  if(!handle||!client||!journal||!formationRead||!completion){
    if(completion)completion(nil,[NSError errorWithDomain:@"org.saomd.scout-native-coordinator" code:2 userInfo:nil]);return;
  }
  SAOScoutNativeCoordinator *coordinator=[[SAOScoutNativeCoordinator alloc]initWithJournal:journal];
  [coordinator finishWithClient:client mapping:mapping readWitness:^NSDictionary *{
    return sao_read_captured_scout_witness(hold.get(),formationRead());
  } apply:^BOOL(NSDictionary *transaction,NSDictionary *profile,NSArray *native){
    return sao_deliver_captured_scout_draw(hold.get(),transaction[@"receipt"],transaction[@"selection"],transaction[@"before"],profile,transaction[@"native_before"],native);
  } completion:completion];
}
