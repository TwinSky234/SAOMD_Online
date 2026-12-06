#include "../native/AbilityBoardDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <type_traits>
static unsigned checks;static void require(bool ok){if(!ok)std::abort();++checks;}
template<class F>const void *table(const F &f){static_assert(sizeof(F)==32);void *p=nullptr;std::memcpy(&p,reinterpret_cast<const unsigned char *>(&f)+24,8);return *static_cast<void **>(p);}
static_assert(std::is_same<decltype(saomd::AbilityBoardHTTPClosure::completion),std::function<void(void *,bool)>>::value,"Original board parser has two callback arguments");
static void originalShape(void *state,void *http,const saomd::NativeValueMap *map,const std::int32_t *status){
 require(!http&&status&&*status==200&&map->count("released_node_ids")==1);
 auto closure=static_cast<saomd::AbilityBoardHTTPClosure *>(state);
 // Match native 0x5b91a0..0x5b91ac: there is no third/status argument.
 closure->completion(new int(149),true);
}
int main(){
 unsigned calls=0;std::unique_ptr<saomd::AbilityBoardDelivery> held;
 {std::function<void(void *,bool)> callback=[&](void *board,bool ok){require(board&&ok&&*static_cast<int *>(board)==149);delete static_cast<int *>(board);++calls;};held=std::make_unique<saomd::AbilityBoardDelivery>(&callback,table(callback));}
 saomd::NativeValueMap map;map.emplace("released_node_ids",saomd::NativeValue::vector({}));
 require(!held->consumed());require(held->deliver(map,originalShape));require(held->consumed()&&calls==1);held->fail();require(calls==1);
 bool rejected=false;try{held->deliver(map,originalShape);}catch(const std::invalid_argument&){rejected=true;}require(rejected&&calls==1);
 unsigned failed=0;std::function<void(void *,bool)> no=[&](void *board,bool ok){require(!board&&!ok);++failed;};saomd::AbilityBoardDelivery error(&no,table(no));
 auto fail=[](void *state,void *,const saomd::NativeValueMap *,const std::int32_t *){static_cast<saomd::AbilityBoardHTTPClosure *>(state)->completion(nullptr,false);};require(!error.deliver(map,fail));error.fail();require(failed==1);
 saomd::AbilityBoardDelivery missing(&no,table(no));auto empty=[](void *,void *,const saomd::NativeValueMap *,const std::int32_t *){};rejected=false;
 try{missing.deliver(map,empty);}catch(const std::runtime_error&){rejected=true;}require(rejected&&!missing.consumed());missing.fail();require(failed==2);
 printf("PASS: %u original two-argument ability board, retained lifetime and exactly-once assertions.\n",checks);
}
