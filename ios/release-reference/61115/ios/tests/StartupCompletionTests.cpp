#include "../native/StartupCompletionGate.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
static unsigned checks,calls;static void require(bool n){if(!n)std::abort();++checks;}
int main(){
  bool current=true;std::function<void()> callback=[&]{++calls;};
  void *target=nullptr;std::memcpy(&target,reinterpret_cast<unsigned char *>(&callback)+24,8);auto table=*static_cast<void **>(target);
  auto nativeFirst=std::make_unique<saomd::StartupCompletionGate>(&callback,table,[&]{return current;});
  auto resourcesFirst=std::make_unique<saomd::StartupCompletionGate>(&callback,table,[&]{return current;});
  auto stale=std::make_unique<saomd::StartupCompletionGate>(&callback,table,[&]{return current;});
  auto cancelled=std::make_unique<saomd::StartupCompletionGate>(&callback,table,[&]{return current;});
  callback=nullptr; // Original stack callback can expire before asset HTTP.
  require(!nativeFirst->nativeCompleted()&&calls==0);require(!nativeFirst->nativeCompleted()&&calls==0);
  require(nativeFirst->resourcesVerified()&&calls==1&&nativeFirst->delivered());
  require(!nativeFirst->resourcesVerified()&&!nativeFirst->nativeCompleted()&&calls==1);
  require(!resourcesFirst->resourcesVerified()&&calls==1);require(!resourcesFirst->resourcesVerified()&&calls==1);
  require(resourcesFirst->nativeCompleted()&&calls==2);require(!resourcesFirst->nativeCompleted()&&calls==2);
  require(!stale->nativeCompleted());current=false;require(!stale->resourcesVerified()&&calls==2);
  current=true;require(!stale->resourcesVerified()&&calls==2); // Obsolete requests cannot revive.
  require(!cancelled->resourcesVerified());cancelled->cancel();require(!cancelled->nativeCompleted()&&calls==2);
  std::unique_ptr<saomd::StartupCompletionGate> reentrant;
  callback=[&]{++calls;require(!reentrant->nativeCompleted());require(!reentrant->resourcesVerified());};
  std::memcpy(&target,reinterpret_cast<unsigned char *>(&callback)+24,8);table=*static_cast<void **>(target);
  reentrant=std::make_unique<saomd::StartupCompletionGate>(&callback,table,[&]{return current;});callback=nullptr;
  require(!reentrant->resourcesVerified());require(reentrant->nativeCompleted()&&calls==3);
  printf("PASS: %u original startup completion, resource ordering, stale scene and callback lifetime assertions.\n",checks);
}
