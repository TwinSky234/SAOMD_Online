#include "../native/StartupProfileImport.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace saomd;
static unsigned checks,parses,progress;static bool retire=false;static bool live=true;
alignas(8) static unsigned char user[0x158]{};
static void require(bool ok){if(!ok)std::abort();++checks;}
template<class T>void put(void *p,std::size_t offset,T value){std::memcpy(static_cast<unsigned char *>(p)+offset,&value,sizeof(value));}
template<class F>void reject(F f){bool bad=false;try{f();}catch(...){bad=true;}require(bad);}
static void begin(){++progress;}
static void parser(void *p,void *,const NativeValueMap *,const std::int32_t *code){
 ++parses;auto closure=static_cast<StartupProfileHTTPClosure *>(p);require(*code==0&&closure->uid==123456789);
 put(user,0,closure->uid);put(user,0x90,std::uint32_t(2));if(retire)live=false;StartupUserAllView data;data.user=user;closure->completion(data,true,std::string());
}
int main(){
 alignas(8) unsigned char api[0x1c0]{};unsigned calls=0,failures=0,intents=0,disposed=0;bool sceneThrows=false;
 auto reset=[&]{std::memset(api,0,sizeof(api));put(api,0x80,std::uint64_t(1));live=true;retire=false;};reset();
 auto make=[&]{
  StartupUserAllReply cb=[api=static_cast<void *>(api),&calls,&failures,&sceneThrows](const StartupUserAllView &data,bool ok,const std::string &){
   if(!ok){require(!data.user);++failures;return;}
   require(scoutRead<std::uint64_t>(api,0x80)==123456789&&data.user==user);
   put(api,0x60,data.user);++calls;if(sceneThrows)throw std::runtime_error("Scene threw after original adoption");
  };
  void *callable=scoutRead<void *>(&cb,24);return std::make_unique<StartupProfileImport>(&cb,*static_cast<void **>(callable),api,123456789);
 };
 NativeValueMap root{{"user",NativeValue::map({{"info",NativeValue::map({})}})}};
 for(const char *key:{"title","party","extra_party","character","equipment","item","function_lock"})root[key]=NativeValue::vector({});
 root["party"]=NativeValue::vector({NativeValue::map({})});root["character"]=NativeValue::vector({NativeValue::map({})});
 auto accept=[](const StartupUserAllView &data){return data.user==user;};
 auto intent=[&](const StartupUserAllView &data){require(data.user==user&&scoutRead<std::uint64_t>(api,0x80)==1);++intents;return true;};
 auto dispose=[&](const StartupUserAllView &data){require(data.user==user);++disposed;};
 auto source=[](const NativeValueMap &){return true;};auto authorize=[](){return live;};
 auto first=make();reject([&]{first->deliver({},parser,begin,authorize,source,accept,intent,dispose);});require(parses==0&&calls==0);
 require(first->deliver(root,parser,begin,authorize,source,accept,intent,dispose));
 require(first->transferred()&&calls==1&&intents==1&&disposed==0&&parses==1&&progress==1);
 auto saved=std::vector<unsigned char>(api,api+sizeof(api));reject([&]{make();});require(saved==std::vector<unsigned char>(api,api+sizeof(api))&&scoutRead<std::uint32_t>(user,0x90)==2);
 reject([&]{first->deliver(root,parser,begin,authorize,source,accept,intent,dispose);});require(calls==1);
 reset();auto denied=make();live=false;require(!denied->deliver(root,parser,begin,authorize,source,accept,intent,dispose));require(parses==1&&failures==0&&scoutRead<std::uint64_t>(api,0x80)==1);
 reset();auto invalid=make();require(!invalid->deliver(root,parser,begin,authorize,[](const NativeValueMap &)->bool{throw std::invalid_argument("Unknown master");},accept,intent,dispose));require(parses==1&&failures==1);
 reset();auto unowned=make();require(!unowned->deliver(root,parser,begin,authorize,source,[](const StartupUserAllView &){return false;},intent,dispose));require(disposed==1&&failures==2&&intents==1&&scoutRead<std::uint64_t>(api,0x80)==1);
 reset();auto unsaved=make();require(!unsaved->deliver(root,parser,begin,authorize,source,accept,[](const StartupUserAllView &){return false;},dispose));require(disposed==2&&failures==3&&scoutRead<std::uint64_t>(api,0x80)==1);
 reset();auto stale=make();retire=true;require(!stale->deliver(root,parser,begin,authorize,source,accept,intent,dispose));require(disposed==3&&failures==3&&scoutRead<std::uint64_t>(api,0x80)==1);
 reset();auto retiredBeforeParse=make();auto previousParses=parses;
 require(!retiredBeforeParse->deliver(root,parser,begin,authorize,[](const NativeValueMap &){live=false;return true;},accept,intent,dispose));
 require(parses==previousParses&&failures==3&&disposed==3&&scoutRead<std::uint64_t>(api,0x80)==1);
 reset();put(api,0x80,std::uint64_t(999999999));reject([&]{make();});
 reset();std::uintptr_t oldItems[1]={42};put(api,0xc8,reinterpret_cast<std::uintptr_t>(oldItems));put(api,0xd0,reinterpret_cast<std::uintptr_t>(oldItems+1));put(api,0xd8,reinterpret_cast<std::uintptr_t>(oldItems+1));reject([&]{make();});
 reset();auto throwing=make();sceneThrows=true;reject([&]{throwing->deliver(root,parser,begin,authorize,source,accept,intent,dispose);});
 require(throwing->transferred()&&calls==2&&intents==2&&disposed==3&&failures==3&&scoutRead<std::uint64_t>(api,0x80)==123456789&&scoutRead<void *>(api,0x60)==user);
 reset();sceneThrows=false;
 StartupUserAllReply deferredCallback=[api=static_cast<void *>(api)](const StartupUserAllView &data,bool ok,const std::string &){require(ok&&data.user==user);put(api,0x60,data.user);};
 auto deferredTarget=scoutRead<void *>(&deferredCallback,24);
 StartupProfileImport deferred(&deferredCallback,*static_cast<void **>(deferredTarget),api);
 reject([&]{deferred.deliver(root,parser,begin,authorize,source,accept,intent,dispose);});
 deferred.bindWireID(123456789);reject([&]{deferred.bindWireID(123456789);});
 require(deferred.deliver(root,parser,begin,authorize,source,accept,intent,dispose)&&deferred.transferred());
 printf("PASS: %u original full-profile carrier, first UID binding, durable-intent ordering and existing-profile preservation assertions.\n",checks);
}
