#import "../backend/SAOStartupLedger.h"
#import "../backend/SAOStartupFileMap.h"
#include "StartupCompletionGate.hpp"
#include "StartupCompletionService.hpp"
#include <memory>
namespace {
template<class T>T read(const void *p,std::size_t n){T v;std::memcpy(&v,static_cast<const unsigned char *>(p)+n,sizeof(v));return v;}
struct CompletionHandle {
  std::shared_ptr<saomd::StartupCompletionGate> gate;
  std::function<void()> wrapper;
};
}
// At original dialog factory b2f978, replace only its callback argument x2.
// Its original function copier owns a copy of wrapper after factory return.
// Native completion can arrive before missing-UI downloads finish, or vice versa.
extern "C" void *sao_capture_startup_completion(SAOStartupLedger *ledger,NSString *owner,
    const void *container,std::uintptr_t image,std::uintptr_t returnAddress,BOOL(^current)(void),const void **replacement) noexcept {
  if(replacement)*replacement=nullptr;
  if(!ledger||!owner||!container||!image||!current||!replacement||!NSThread.isMainThread)return nullptr;
  if(![[ledger snapshotForOwner:owner][@"phase"] isEqual:@"ACCOUNT_BOUND"]||!current())return nullptr;
  try{
    auto target=read<const void *>(container,24);if(!target||read<std::uintptr_t>(target,0)!=image+0x1174470)return nullptr;
    auto method=read<std::uintptr_t>(target,8);auto scene=read<const void *>(target,24);
    unsigned phase=0;
    if(returnAddress==image+0x32bbc8&&method==image+0x32d36c)phase=18;
    else if(returnAddress==image+0x32bf2c&&method==image+0x32d338)phase=20;
    else return nullptr;
    if(read<std::int64_t>(target,16)!=0||!scene||read<std::uintptr_t>(scene,0)!=image+0x1173550||read<std::uint8_t>(scene,0x308)!=phase)return nullptr;
    NSDictionary *initial=[ledger snapshotForOwner:owner];NSString *enrollment=[initial[@"enrollment"] copy];
    auto gate=std::make_shared<saomd::StartupCompletionGate>(container,reinterpret_cast<void *>(image+0x1174470),[=]{
      // current checks scene generation/owner BEFORE touching the raw scene.
      if(!NSThread.isMainThread||!current())return false;
      NSDictionary *state=[ledger snapshotForOwner:owner];
      return [state[@"phase"] isEqual:@"ACCOUNT_BOUND"]&&[state[@"enrollment"] isEqual:enrollment]&&
        read<std::uintptr_t>(scene,0)==image+0x1173550&&read<std::uint8_t>(scene,0x308)==phase;
    });
    auto handle=new CompletionHandle{gate,[gate]{if(NSThread.isMainThread)gate->nativeCompleted();}};
    *replacement=&handle->wrapper;return handle;
  }catch(...){return nullptr;}
}
extern "C" bool sao_startup_completion_resources_ready(void *handle,SAOStartupFileMap *files) noexcept {
  if(!handle||!files||!NSThread.isMainThread)return false;
  // No boolean supplied by an HTTP response can stand in for actual verified
  // files. The map checks owner, current enrollment and each file's hash.
  static NSArray *names=@[@"fonts/DFP-KaKouGothic-W5.ttf",@"fonts/SAOFont-Regular_v1.ttf",@"fonts/progress_bar_number.fnt",@"fonts/progress_bar_number.png",
    @"ui/common_atlas_s/common_atlas_s.plist",@"ui/common_atlas_s/common_atlas_s.png",@"ui/download/download_bar_s.csb",@"ui/download/download_s.csb",
    @"ui/download/download_s.plist",@"ui/download/download_s.png",@"ui/name_input/name_input_s.csb",@"ui/name_input/name_input_s.plist",@"ui/name_input/name_input_s.png"];
  for(NSString *name in names)if(![files pathForOriginalName:name])return false;
  try{static_cast<CompletionHandle *>(handle)->gate->resourcesVerified();return true;}catch(...){return false;}
}
extern "C" void sao_cancel_startup_completion(void *handle) noexcept {
  if(handle&&NSThread.isMainThread)static_cast<CompletionHandle *>(handle)->gate->cancel();
}
extern "C" void sao_release_startup_completion(void *handle) noexcept {
  if(handle&&NSThread.isMainThread)delete static_cast<CompletionHandle *>(handle);
}
