#include "../native/CoopJoinDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace saomd;
static unsigned checks,calls,failures,parses;static bool corrupt=false;static int selectedSlot=2;
static void require(bool n){if(!n)std::abort();++checks;}
static NativeValueMap response(int slot=2){return {{"data",NativeValue::map({
  {"room_name",NativeValue::string("43463")},{"slot_no",NativeValue::signedInteger(slot)},
  {"quest_key",NativeValue::unsignedInteger(1002001)},{"quest_level",NativeValue::signedInteger(3)}})}};}
static void parser(void *p,void *,const NativeValueMap *,const std::int32_t *code){
  ++parses;std::string room=corrupt?"43464":"43463";
  static_cast<CoopJoinHTTPClosure *>(p)->completion(&room,selectedSlot,1002001,CoopDifficulty(3),true,*code);
}
template<class F> static void rejects(F f){bool rejected=false;try{f();}catch(const std::exception &){rejected=true;}require(rejected);}
int main(){
  std::string copied;
  std::function<void(std::string *,std::int32_t,std::uint32_t,CoopDifficulty,bool,std::int32_t)> callback=
    [&](std::string *room,int slot,unsigned quest,CoopDifficulty diff,bool ok,int code){
      if(!ok){require(room&&room->empty()&&slot==0&&quest==0&&diff==CoopDifficulty(0)&&code==-1);++failures;return;}
      require(*room=="43463"&&slot==selectedSlot&&quest==1002001&&diff==CoopDifficulty(3)&&ok&&code==0);copied=*room;++calls;
    };
  void *target=nullptr;std::memcpy(&target,reinterpret_cast<unsigned char *>(&callback)+24,8);void *table=*static_cast<void **>(target);
  auto first=std::make_unique<CoopJoinDelivery>(&callback,table);
  auto second=std::make_unique<CoopJoinDelivery>(&callback,table);
  auto pending=std::make_unique<CoopJoinDelivery>(&callback,table);
  auto failed=std::make_unique<CoopJoinDelivery>(&callback,table);auto stale=std::make_unique<CoopJoinDelivery>(&callback,table);
  callback=nullptr; // HTTP outlives the driver stack container.
  CoopJoinAdmission admission{"43463",2,1002001,CoopDifficulty(3)};
  for(const char *key:{"room_name","slot_no","quest_key","quest_level"}){
    auto bad=response();auto data=bad.at("data").asMap();data.erase(key);bad["data"]=NativeValue::map(std::move(data));
    rejects([&]{first->deliver(bad,admission,parser);});
  }
  auto directory=response();directory["data"]=NativeValue::map({{"party_id",NativeValue::signedInteger(43463)}});
  rejects([&]{first->deliver(directory,admission,parser);});
  auto wrong=response();wrong["data"]=NativeValue::map({{"room_name",NativeValue::string("43463")},{"slot_no",NativeValue::signedInteger(43463)},
    {"quest_key",NativeValue::signedInteger(1002001)},{"quest_level",NativeValue::signedInteger(3)}});
  rejects([&]{first->deliver(wrong,admission,parser);});require(parses==0&&calls==0);
  auto roomAsSlot=admission;roomAsSlot.slot=43463;
  rejects([&]{first->deliver(response(43463),roomAsSlot,parser);});require(parses==0);
  require(first->deliver(response(),admission,parser));require(calls==1&&copied=="43463");
  rejects([&]{first->deliver(response(),admission,parser);});require(parses==1&&calls==1);
  corrupt=true;require(!second->deliver(response(),admission,parser));require(calls==1&&parses==2&&failures==1);
  require(!second->fail(true)&&failures==1);
  require(failed->fail(true)&&failures==2&&!failed->fail(true));
  require(!stale->fail(false)&&!stale->fail(true)&&failures==2);
  rejects([&]{second->deliver(response(),admission,parser);});
  corrupt=false;selectedSlot=0;auto awaiting=admission;awaiting.slot=0;
  require(pending->deliver(response(0),awaiting,parser)&&calls==2&&parses==3);
  std::printf("PASS: %u original co-op join callback ownership, exact admission and slot separation assertions.\n",checks);
}
