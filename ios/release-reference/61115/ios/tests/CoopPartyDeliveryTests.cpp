#include "../native/CoopPartyDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace saomd;
static unsigned checks,parses,calls,destroyed;static int party;
static void require(bool n){if(!n)std::abort();++checks;}
static void parser(void *p,void *,const NativeValueMap *,const std::int32_t *code){
  ++parses;static_cast<CoopPartyHTTPClosure *>(p)->completion(&party,true,*code);
}
static NativeValueMap response(){return {{"data",NativeValue::map({})}};}
int main(){
  bool success=true,throwing=false;std::unique_ptr<CoopPartyDelivery> first,rejected,stale,failed,broken;
  {
    std::function<void(void *,bool,std::int32_t)> callback=[&](void *value,bool ok,int code){
      ++calls;require(ok==success&&code==(success?0:-1)&&value==(success?&party:nullptr));
      if(throwing)throw std::runtime_error("Synthetic scene throw after ownership transfer");
    };
    void *target=nullptr;std::memcpy(&target,reinterpret_cast<unsigned char *>(&callback)+24,8);auto table=*static_cast<void **>(target);
    first=std::make_unique<CoopPartyDelivery>(&callback,table);rejected=std::make_unique<CoopPartyDelivery>(&callback,table);
    stale=std::make_unique<CoopPartyDelivery>(&callback,table);failed=std::make_unique<CoopPartyDelivery>(&callback,table);
    broken=std::make_unique<CoopPartyDelivery>(&callback,table);
  } // All original stack functors expire before the response.
  auto destroy=[](void *p){require(p==&party);++destroyed;};
  auto accept=[](const void *p){return p==&party;};
  bool bad=false;try{first->deliver({},parser,accept,destroy);}catch(...){bad=true;}
  require(bad&&parses==0&&calls==0);
  require(first->deliver(response(),parser,accept,destroy)&&parses==1&&calls==1&&destroyed==0);
  require(!first->fail(true)&&calls==1);
  bad=false;try{first->deliver(response(),parser,accept,destroy);}catch(...){bad=true;}require(bad&&parses==1);
  success=false;require(!rejected->deliver(response(),parser,[](const void *){return false;},destroy)&&calls==2&&destroyed==1);
  require(!rejected->fail(true)&&calls==2);
  require(!stale->fail(false)&&!stale->fail(true)&&calls==2);
  success=false;require(failed->fail(true)&&calls==3);require(!failed->fail(true)&&calls==3);
  success=true;throwing=true;bad=false;
  try{broken->deliver(response(),parser,accept,destroy);}catch(...){bad=true;}
  require(bad&&calls==4&&destroyed==1&&!broken->fail(true)&&broken->transferred());
  printf("PASS: %u original Party callback ownership, stale action, error delivery and rejection cleanup assertions.\n",checks);
}
