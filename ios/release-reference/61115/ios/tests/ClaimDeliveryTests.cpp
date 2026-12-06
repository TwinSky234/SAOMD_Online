#include "../native/ClaimDelivery.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;
static void require(bool n){if(!n)std::abort();++checks;}
template<class F>const void *table(const F &f){void *p=nullptr;std::memcpy(&p,reinterpret_cast<const unsigned char *>(&f)+24,8);return *static_cast<void **>(p);}
static void parser(void *state,void *http,const saomd::NativeValueMap *map,const std::int32_t *response){
  require(!http && response && *response==200 && map->count("diamond")==1);
  auto closure=static_cast<saomd::ClaimHTTPClosure *>(state);
  // A stand-in for the native decoder's OWNED output, not a game ABI model.
  auto reward=new int(19);closure->completion(reward,true,*response);
}
int main(){
  unsigned invoked=0;
  std::function<void(void *,bool,std::int32_t)> callback=[&](void *p,bool ok,std::int32_t response){
    require(ok && response==200 && p && *static_cast<int *>(p)==19);delete static_cast<int *>(p);++invoked;
  };
  saomd::ClaimDelivery delivery(&callback,table(callback));
  saomd::NativeValueMap map;map.emplace("diamond",saomd::NativeValue::signedInteger(19));
  require(delivery.deliver(map,parser));require(invoked==1);delivery.fail();require(invoked==1);
  bool rejected=false;try{delivery.deliver(map,parser);}catch(const std::invalid_argument&){rejected=true;}require(rejected);
  unsigned failed=0;
  std::function<void(void *,bool,std::int32_t)> no=[&](void *p,bool ok,std::int32_t r){require(!p && !ok && r==-1);++failed;};
  saomd::ClaimDelivery error(&no,table(no));
  auto fail=[](void *state,void *,const saomd::NativeValueMap *,const std::int32_t *){static_cast<saomd::ClaimHTTPClosure *>(state)->completion(nullptr,false,-1);};
  require(!error.deliver(map,fail));error.fail();require(failed==1);
  std::printf("PASS: %u claim parser carrier, callback and exactly-once delivery assertions.\n",checks);
}
