#include "../native/StartupProfileDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace saomd;
static unsigned checks,calls,prepared;static void require(bool n){if(!n)std::abort();++checks;}
int main(){
  int user=7;StartupUserAllView payload{&user};const StartupUserAllView *expected=&payload;
  bool success=true;std::unique_ptr<StartupProfileDelivery> first,bad,stale,failed,throwing;
  std::string text="native message";
  {
    StartupUserAllReply original=[&](const StartupUserAllView &data,bool ok,const std::string &message){
      ++calls;require(ok==success);
      if(ok)require(&data==expected&&data.user==&user&&message==text);
      else require(!data.user&&message.empty());
    };
    void *target=nullptr;std::memcpy(&target,reinterpret_cast<unsigned char *>(&original)+24,8);auto table=*static_cast<void **>(target);
    first=std::make_unique<StartupProfileDelivery>(&original,table);bad=std::make_unique<StartupProfileDelivery>(&original,table);
    stale=std::make_unique<StartupProfileDelivery>(&original,table);failed=std::make_unique<StartupProfileDelivery>(&original,table);
    throwing=std::make_unique<StartupProfileDelivery>(&original,table);
  } // Original driver callback can expire before the profile HTTP finishes.
  auto apply=[&](void *p){require(p==&user);++prepared;return true;};
  require(first->complete(payload,true,text,true,apply)&&calls==1&&prepared==1);
  require(!first->complete(payload,true,text,true,apply)&&!first->fail(true)&&calls==1&&prepared==1);
  success=false;
  require(!bad->complete(payload,true,text,true,[](void *){return false;})&&calls==2);
  require(!stale->complete(payload,true,text,false,apply)&&calls==2&&prepared==1);
  require(!stale->fail(true)&&calls==2); // A retired scene cannot be revived.
  require(failed->fail(true)&&calls==3);require(!failed->fail(true)&&calls==3);
  require(!throwing->complete(payload,true,text,true,[](void *)->bool{throw std::runtime_error("Synthetic decode failure");})&&calls==4);
  require(first->transferred()&&!bad->transferred()&&!stale->transferred()&&!failed->transferred()&&!throwing->transferred());
  StartupUserAllReply scene=[&](const StartupUserAllView &,bool ok,const std::string &){require(ok);throw std::runtime_error("Scene threw after adoption");};
  void *target=nullptr;std::memcpy(&target,reinterpret_cast<unsigned char *>(&scene)+24,8);
  StartupProfileDelivery adopted(&scene,*static_cast<void **>(target));bool threw=false;
  try{adopted.complete(payload,true,text,true,apply);}catch(...){threw=true;}
  require(threw&&adopted.transferred()&&!adopted.fail(true));
  require(user==7&&payload.user==&user); // The ownership carrier was not copied or edited.
  printf("PASS: %u startup profile borrowed-payload, reference ABI, error, stale-scene and callback lifetime assertions.\n",checks);
}
