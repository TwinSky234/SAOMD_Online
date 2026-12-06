#include "DownloadScreenService.hpp"
#include "DownloadScreenProgress.hpp"
#include <memory>
#include <cstring>
#include <string>
#include <cstdlib>
#import <CommonCrypto/CommonDigest.h>
namespace {
template<class T>T read(const void *p,std::size_t offset){T value{};std::memcpy(&value,static_cast<const unsigned char *>(p)+offset,sizeof(value));return value;}
using Screen=saomd::DownloadScreenProgress;
void *scoutProgressUI=nullptr;
void *ownedDownloadTips=nullptr;
// Shared state has no owned scene. Destroy invalidates before HTTP blocks die.
struct DownloadScreenHandle {std::shared_ptr<Screen> state;};
Screen::Registration registration(std::uintptr_t image){
  void *manager=reinterpret_cast<void *(*)()>(image+0x4c2adc)();if(!manager)return {};
  auto callable=read<void *>(manager,0x38);if(!callable)return {};
  if(read<std::uintptr_t>(callable,0)!=image+0x10b5588||read<std::uintptr_t>(callable,8)!=image+0x86538||read<std::int64_t>(callable,16)!=0)return {};
  auto layer=read<void *>(callable,24);if(!layer)return {};
  if(read<std::uintptr_t>(layer,0)!=image+0x10b4f30)return {};
  return {callable,layer,read<void *>(layer,0x2d8),read<std::uint8_t>(layer,0x2e8)==0};
}
void *runningScene(std::uintptr_t image){
  auto director=reinterpret_cast<void *(*)()>(image+0x9ccc70)();
  return director&&!read<void *>(director,0x170)?read<void *>(director,0x168):nullptr;
}
}
extern "C" void sao_show_original_download_tips(std::uintptr_t image) noexcept {
 if(!NSThread.isMainThread||!image||ownedDownloadTips||
    ![NSBundle.mainBundle.infoDictionary[@"SAOMDSectionDownloads"]boolValue])return;
 try{
  auto scene=runningScene(image);if(!scene)return;
  auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();if(!master)return;
  if(!read<void *>(master,0x420)){
   // The retired DownloadModule waits for its own CDN manifest before showing
   // tips. Bootstrap only the signed original tips table, then use its actual
   // DownloadTipsUI factory. This does not access profile or party cells.
   if(read<std::uint64_t>(master,0x428)!=0)return;
   auto url=[NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:@"en/data/tips_download.bin"];
   NSData *data=[NSData dataWithContentsOfURL:url];if(data.length!=2288)return;
   unsigned char hash[CC_SHA256_DIGEST_LENGTH];CC_SHA256(data.bytes,(CC_LONG)data.length,hash);
   NSMutableString *sha=[NSMutableString string];for(auto b:hash)[sha appendFormat:@"%02x",b];
   if(![sha isEqual:@"659f40744748abfc66b5ba539ff1ab587674490d659bf04a245d4f89379060e3"])return;
   auto bytes=std::malloc(data.length);if(!bytes)return;std::memcpy(bytes,data.bytes,data.length);
   const std::uint64_t size=data.length;
   std::memcpy(static_cast<unsigned char *>(master)+0x420,&bytes,sizeof(bytes));
   std::memcpy(static_cast<unsigned char *>(master)+0x428,&size,sizeof(size));
  }
  auto tips=reinterpret_cast<void *(*)()>(image+0xe3c98)();
  if(!tips||read<std::uintptr_t>(tips,0)!=image+0x11a2260)return;
  reinterpret_cast<void(*)(void *)>(image+0xb6a9a4)(tips);
  auto table=read<void *>(scene,0);
  read<void(*)(void *,void *,int,const std::string &)>(table,0x208)(scene,tips,9999,std::string("SAOMDOriginalDownloadTips"));
  ownedDownloadTips=tips;
 }catch(...){}
}
extern "C" void sao_hide_original_download_tips(std::uintptr_t image) noexcept {
 if(!NSThread.isMainThread||!image||!ownedDownloadTips)return;
 auto tips=ownedDownloadTips;ownedDownloadTips=nullptr;
 try{
  reinterpret_cast<void(*)(void *)>(image+0x9f6310)(tips);
  reinterpret_cast<void(*)(void *)>(image+0xb6a9b4)(tips);
 }catch(...){}
}
extern "C" void *sao_open_download_progress(std::uintptr_t image) noexcept {
  if(!NSThread.isMainThread||!image||scoutProgressUI)return nullptr;
  void *retained=nullptr;
  try{
    if(auto active=registration(image);active&&active.visible)return nullptr;
    auto scene=runningScene(image);if(!scene)return nullptr;
    auto ui=reinterpret_cast<void *(*)()>(image+0x86a00)();
    if(!ui||read<std::uintptr_t>(ui,0)!=image+0x10baa18||
       !reinterpret_cast<void *(*)(void *,int)>(image+0x9f57ac)(ui,1))return nullptr;
    // The native factory autoreleases its result. Hold a reference until the
    // transfer finishes, even if the scene leaves before the reply arrives.
    reinterpret_cast<void (*)(void *)>(image+0xb6a9a4)(ui);
    retained=ui;
    auto vtable=read<void *>(scene,0);
    auto add=read<void (*)(void *,void *,int,const std::string &)>(vtable,0x208);
    add(scene,ui,10000,std::string("SAOMDResourceDownload"));
    // The factory hides its children. Use the original DownloadLayer's
    // show-bar callback sequence after mounting the standalone widget.
    reinterpret_cast<void (*)(void *,bool)>(image+0x93c94)(ui,true);
    reinterpret_cast<void (*)(void *,bool)>(image+0x9416c)(ui,true);
    scoutProgressUI=ui;
    sao_show_original_download_tips(image);
    return ui;
  }catch(...){
    if(retained)reinterpret_cast<void (*)(void *)>(image+0xb6a9b4)(retained);
    return nullptr;
  }
}
extern "C" bool sao_update_download_progress(std::uintptr_t image,void *ui,NSDictionary *p) noexcept {
  if(!NSThread.isMainThread||!ui||!image)return false;
  try{
    auto scene=runningScene(image);
    if(!scene||read<void *>(ui,0x1a0)!=scene||!read<std::uint8_t>(ui,0x6b1))return false;
    auto count=[p[@"total_download_files"] unsignedIntValue];
    auto done=[p[@"downloaded_files"] unsignedIntValue];
    auto size=[p[@"total_download_bytes"] unsignedLongLongValue];
    auto bytes=[p[@"downloaded_bytes"] unsignedLongLongValue];
    if(!count||count>INT32_MAX||done>count||!size||bytes>size)return false;
    reinterpret_cast<void (*)(void *,std::int32_t,std::int32_t,float)>(image+0x939e8)(ui,done,count,
      static_cast<float>(100.0*static_cast<double>(bytes)/static_cast<double>(size)));
    return true;
  }catch(...){return false;}
}
extern "C" void sao_close_download_progress(std::uintptr_t image,void *ui) noexcept {
  if(!NSThread.isMainThread||!ui||ui!=scoutProgressUI||!image)return;
  scoutProgressUI=nullptr;
    sao_hide_original_download_tips(image);
  reinterpret_cast<void (*)(void *)>(image+0x9f6310)(ui);
  reinterpret_cast<void (*)(void *)>(image+0xb6a9b4)(ui);
}
extern "C" void *sao_create_download_screen(std::uintptr_t image) noexcept {
  if(!NSThread.isMainThread||!image)return nullptr;
  try{return new DownloadScreenHandle{std::make_shared<Screen>([image]{return registration(image);},
    [image](void *ui,bool visible){reinterpret_cast<void (*)(void *,bool)>(image+0x93c94)(ui,visible);},
    [image](void *ui,std::int32_t done,std::int32_t total,float percent){reinterpret_cast<void (*)(void *,std::int32_t,std::int32_t,float)>(image+0x939e8)(ui,done,total,percent);})};}
  catch(...){return nullptr;}
}
extern "C" void sao_destroy_download_screen(void *screen) noexcept {
  if(!screen||!NSThread.isMainThread)return;
  auto handle=static_cast<DownloadScreenHandle *>(screen);handle->state->entered(nullptr);delete handle;
}
extern "C" std::uint64_t sao_download_screen_entered(void *screen,void *layer) noexcept {
  if(!screen||!layer||!NSThread.isMainThread)return 0;
  try{return static_cast<DownloadScreenHandle *>(screen)->state->entered(layer);}catch(...){return 0;}
}
extern "C" std::uint64_t sao_download_screen_bind_registered(void *screen,std::uintptr_t image) noexcept {
  if(!screen||!image||!NSThread.isMainThread)return 0;
  try{
    auto current=registration(image);if(!current)return 0;
    return static_cast<DownloadScreenHandle *>(screen)->state->entered(current.layer);
  }catch(...){return 0;}
}
extern "C" bool sao_download_screen_leaving(void *screen,void *layer) noexcept {
  if(!screen||!layer||!NSThread.isMainThread)return false;
  return static_cast<DownloadScreenHandle *>(screen)->state->leaving(layer);
}
extern "C" bool sao_download_screen_progress(void *screen,std::uint64_t token,NSDictionary *progress) noexcept {
  if(!screen||!token||!NSThread.isMainThread||![progress isKindOfClass:NSDictionary.class])return false;
  try{
    for(NSString *key in @[@"downloaded_files",@"total_download_files",@"downloaded_bytes",@"total_download_bytes"]){
      id n=progress[key];if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
        [n doubleValue]<0||[n doubleValue]>9007199254740991.0||[n doubleValue]!=[n unsignedLongLongValue])return false;
    }
    return static_cast<DownloadScreenHandle *>(screen)->state->progress(token,
      [progress[@"downloaded_files"]unsignedLongLongValue],[progress[@"total_download_files"]unsignedLongLongValue],
      [progress[@"downloaded_bytes"]unsignedLongLongValue],[progress[@"total_download_bytes"]unsignedLongLongValue]);
  }catch(...){return false;}
}
extern "C" bool sao_prepare_original_startup_resources(void *screen,std::uint64_t token,SAOStartupResources *resources,
    NSString *owner,SAOStartupLedger *ledger,BOOL (^current)(void),void (^completion)(NSDictionary *,NSError *)) noexcept {
  if(!screen||!token||!resources||!owner||!ledger||!current||!completion||!NSThread.isMainThread)return false;
  try {
    auto state=static_cast<DownloadScreenHandle *>(screen)->state;
    [resources prepareForFreshOwner:owner ledger:ledger ownerIsCurrent:current progress:^(NSDictionary *p){
      // SAOStartupResources dispatches progress on main. Recheck the CURRENT
      // original registration on every update; no retained callback/scene use.
      if(!NSThread.isMainThread)return;
      state->progress(token,[p[@"downloaded_files"] unsignedLongLongValue],[p[@"total_download_files"] unsignedLongLongValue],
        [p[@"downloaded_bytes"] unsignedLongLongValue],[p[@"total_download_bytes"] unsignedLongLongValue]);
    } completion:^(NSDictionary *result,NSError *error){
      // The pinned subset is NOT the entire release. Never dispatch a fake
      // native completion event or finish the tutorial/download state here.
      completion(result,error);
    }];return true;
  }catch(...){return false;}
}
