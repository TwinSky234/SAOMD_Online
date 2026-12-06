#pragma once
#include "StartupProfileDelivery.hpp"
#include "NativeValue.hpp"
#include "ScoutRoster.hpp"
namespace saomd {
// Original RealDriver5a5d14 carrier. Unlike the local delegate, this parser
// constructs the supplied owned characters and parties, not the offline list.
struct StartupProfileHTTPClosure {
 void *unused=nullptr,*driver=nullptr;StartupUserAllReply completion;std::uint64_t uid=0;
};
static_assert(offsetof(StartupProfileHTTPClosure,completion)==0x10);
static_assert(offsetof(StartupProfileHTTPClosure,uid)==0x30);
static_assert(sizeof(StartupProfileHTTPClosure)==0x38);
using StartupProfileParser=void(*)(void *,void *,const NativeValueMap *,const std::int32_t *);
inline bool emptyStartupProfile(const void *api){
 if(!api||scoutRead<const void *>(api,0x60))return false;
 for(auto offset:{0xc8,0xe0,0xf8,0x110,0x188,0x1a8}){
  auto begin=scoutRead<std::uintptr_t>(api,offset),end=scoutRead<std::uintptr_t>(api,offset+8),cap=scoutRead<std::uintptr_t>(api,offset+16);
  if(begin!=end||cap<end||begin%8||cap%8||(!begin&&cap))return false;
 }
 return true;
}
// Explicit materialization primitive, NOT namespace enrollment. authorize must
// prove an independently observed fresh namespace, or a verified same-owner
// complete resume checkpoint. Empty in-memory API fields alone do not prove it.
class StartupProfileImport final {
 NativeCallback callback_;void *api_;std::uint64_t old_,wire_;bool used_=false,transferred_=false;
 bool unchanged()const{return emptyStartupProfile(api_)&&scoutRead<std::uint64_t>(api_,0x80)==old_;}
public:
 StartupProfileImport(const void *container,const void *table,void *api,std::uint64_t wire=0):callback_(container,table),api_(api),wire_(wire){
  auto callable=scoutRead<const void *>(container,24);
  if(!api||scoutRead<const void *>(callable,8)!=api||(wire&&(wire<100000000||wire>INT32_MAX)))throw std::invalid_argument("Fresh profile callback identity unavailable");
  old_=scoutRead<std::uint64_t>(api,0x80);
  if((old_!=0&&old_!=1&&old_!=wire_)||!unchanged())throw std::invalid_argument("Existing native profile must not be replaced");
 }
 void bindWireID(std::uint64_t wire){
  if(used_||wire_||wire<100000000||wire>INT32_MAX||!unchanged())throw std::invalid_argument("Fresh profile wire binding unavailable");
  wire_=wire;
 }
 bool transferred()const{return transferred_;}
 bool fail(bool current){
  if(used_)return false;used_=true;
  if(current){StartupUserAllView empty;std::string error;callback_.invoke<const StartupUserAllView &,bool,const std::string &>(empty,false,error);}
  return current;
 }
 bool deliver(const NativeValueMap &map,StartupProfileParser parser,void(*beginProgress)(),
   const std::function<bool()> &authorize,const std::function<bool(const NativeValueMap &)> &preflight,
   const std::function<bool(const StartupUserAllView &)> &accept,
   const std::function<bool(const StartupUserAllView &)> &persistIntent,
   const std::function<void(const StartupUserAllView &)> &disposeRejected){
  if(used_||wire_<100000000||wire_>INT32_MAX||!parser||!beginProgress||!authorize||!preflight||!accept||!persistIntent||!disposeRejected)throw std::invalid_argument("Fresh profile import unavailable");
  // All sections are mandatory; an absent native section must not silently
  // become an empty inventory. The caller additionally validates every master,
  // owned ID, selected party and complete resume field before original code.
  map.at("user").asMap().at("info").asMap();
  for(const char *key:{"title","party","extra_party","character","equipment","item","function_lock"})
   if(map.at(key).asVector().size()>10000)throw std::invalid_argument("Native profile section too large");
  if(map.at("party").asVector().empty()||map.at("character").asVector().empty())throw std::invalid_argument("Owned leader unavailable");
  used_=true;bool replied=false;
  auto fail=[&](bool current){if(!replied){replied=true;if(current){StartupUserAllView empty;std::string error;callback_.invoke<const StartupUserAllView &,bool,const std::string &>(empty,false,error);}}};
  auto live=[&]{try{return authorize()&&unchanged();}catch(...){return false;}};
  if(!live()){fail(false);return false;}
  bool prepared=false;try{prepared=preflight(map);}catch(...){prepared=false;}
  if(!prepared){fail(live());return false;}
  // Preflight can perform storage/master work and retire the owning scene.
  // Do not enter a parser with preference side effects after that retirement.
  if(!live()){fail(false);return false;}
  bool parsed=false;StartupProfileHTTPClosure closure;closure.uid=wire_;
  closure.completion=[&](const StartupUserAllView &data,bool ok,const std::string &message){
   if(parsed)throw std::runtime_error("Repeated original full-profile callback");parsed=true;
   bool current=live(),approved=false;
   if(current&&ok&&data.user&&scoutRead<std::uint64_t>(data.user,0)==wire_)try{approved=accept(data)&&persistIntent(data)&&live();}catch(...){approved=false;}
   if(!approved){disposeRejected(data);fail(current&&live());return;}
   // Persist intent before changing identity, then transfer to the original
   // GameApi continuation. It may consume/free UserInfo synchronously. Never
   // dereference data after invoking it, restore the old UID, or free it twice.
   std::memcpy(static_cast<unsigned char *>(api_)+0x80,&wire_,8);transferred_=true;replied=true;
   callback_.invoke<const StartupUserAllView &,bool,const std::string &>(data,true,message);
  };
  const std::int32_t response=0;
  try{beginProgress();parser(&closure,nullptr,&map,&response);}catch(...){if(!replied)fail(live());throw;}
  if(!parsed)fail(live());return transferred_;
 }
};
}
