#include "../native/CoopUpdateDelivery.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
static void parse(void *object,void *unused,const saomd::NativeValueMap *map,const std::int32_t *http){
 auto closure=static_cast<saomd::CoopUpdateHTTPClosure *>(object);require(!unused&&http&&*http==0);
 auto &v=map->at("code");std::int32_t code;std::memcpy(&code,&v,4);require(v.tag()==2&&code==0);
 closure->completion(nullptr,true,code,*http);
}
int main(){unsigned calls=0;saomd::deliverOriginalCoopDeparture([&](void *p,bool ok,std::int32_t code,std::int32_t http){require(!p&&ok&&code==0&&http==0);++calls;},parse);require(calls==1);
 bool failed=false;try{saomd::deliverOriginalCoopDeparture({},parse);}catch(const std::invalid_argument &){failed=true;}require(failed&&calls==1);
 std::printf("PASS: %u original Depart parser closure, response ABI and exactly-once callback assertions.\n",checks);
}
