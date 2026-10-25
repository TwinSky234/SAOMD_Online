#include "DownloadScreenService.hpp"
#include "DownloadScreenProgress.hpp"
#include <memory>
#include <cstring>
namespace {
template<class T>T read(const void *p,std::size_t offset){T value{};std::memcpy(&value,static_cast<const unsigned char *>(p)+offset,sizeof(value));return value;}
using Screen=saomd::DownloadScreenProgress;
// Shared state has no owned scene. Destroy invalidates before HTTP blocks die.
struct DownloadScreenHandle {std::shared_ptr<Screen> state;};
Screen::Registration registration(std::uintptr_t image){
  void *manager=reinterpret_cast<void *(*)()>(image+0x4c2adc)();if(!manager)return {};
  auto callable=read<void *>(manager,0x38);if(!callable)return {};
  if(read<std::uintptr_t>(callable,0)!=image+0x10b5588||read<std::uintptr_t>(callable,8)!=image+0x86538||read<std::int64_t>(callable,16)!=0)return {};
  auto layer=read<void *>(callable,24);if(!layer)return {};
  return {callable,layer,read<void *>(layer,0x2d8),read<std::uint8_t>(layer,0x2e8)==0};
}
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
  auto DownloadScreenHandle=static_cast<DownloadScreenHandle *>(screen);DownloadScreenHandle->state->entered(nullptr);delete DownloadScreenHandle;
}
extern "C" std::uint64_t sao_download_screen_entered(void *screen,void *layer) noexcept {
  if(!screen||!layer||!NSThread.isMainThread)return 0;
  try{return static_cast<DownloadScreenHandle *>(screen)->state->entered(layer);}catch(...){return 0;}
}
extern "C" bool sao_download_screen_leaving(void *screen,void *layer) noexcept {
  if(!screen||!layer||!NSThread.isMainThread)return false;
  return static_cast<DownloadScreenHandle *>(screen)->state->leaving(layer);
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
