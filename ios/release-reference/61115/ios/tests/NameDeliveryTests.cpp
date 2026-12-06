#include "../native/NameDelivery.hpp"
#include <functional>
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool b){if(!b)std::abort();++checks;}
int main(){
  unsigned calls=0;
  std::function<void(bool,std::int32_t)> callback=[&](bool ok,int code){require(ok&&code==200);++calls;};
  void *original=nullptr;std::memcpy(&original,reinterpret_cast<unsigned char *>(&callback)+24,8);
  auto table=*static_cast<void **>(original);
  saomd::NameDelivery delivery(&callback,table);
  callback=nullptr; // The original driver closure may expire during HTTP.
  require(!delivery.acknowledgeSavedName(false));require(calls==0);
  require(delivery.acknowledgeSavedName(true));require(calls==1);
  bool stopped=false;try{delivery.acknowledgeSavedName(true);}catch(const std::runtime_error&){stopped=true;}
  require(stopped&&calls==1);
  std::printf("PASS: %u saved-name callback ownership and failure suppression assertions.\n",checks);
}
