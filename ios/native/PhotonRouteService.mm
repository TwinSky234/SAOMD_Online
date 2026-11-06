#import "../backend/SAOCoopContract.h"
#include "PhotonRoute.hpp"
#include "PhotonClientRouteService.hpp"
#include "PhotonPacketIdentity.hpp"
#include "PhotonIncomingPacket.hpp"
#include "PhotonActorIdentity.hpp"
#include <memory>
#include <cstring>
// Explicit owned-profile coordinator dispatches these SDK adapters.
// The caller must hold the result through its original constructor/connect
// calls and release it only after the original client retires.
namespace {
// Runtime prefixes supplement the whole-image build609 check at activation.
struct Pin {std::uintptr_t offset;unsigned char bytes[8];};
const Pin pins[]={
      {0x77b67c,{0xf8,0x5f,0xbc,0xa9,0xf6,0x57,0x01,0xa9}},
      {0x77b7e4,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}},
      {0x7a08b4,{0xf6,0x57,0xbd,0xa9,0xf4,0x4f,0x01,0xa9}},
      {0x7a0e74,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}},
      {0x7a0a98,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}}};
saomd::PhotonFunctions photonFunctions(std::uintptr_t image){
    for(const auto &pin:pins)if(std::memcmp(reinterpret_cast<void *>(image+pin.offset),pin.bytes,8))throw std::invalid_argument("Original Photon function changed");
    saomd::PhotonFunctions functions{
      reinterpret_cast<void *(*)(void *,const char32_t *)>(image+0x77b67c),
      reinterpret_cast<void(*)(void *)>(image+0x77b7e4),
      reinterpret_cast<void *(*)(void *)>(image+0x7a08b4),
      reinterpret_cast<void(*)(void *)>(image+0x7a0e74),
      reinterpret_cast<void *(*)(void *,const void *)>(image+0x7a0a98)};
    return functions;
}
saomd::PhotonPacketFunctions packetFunctions(std::uintptr_t image){
  return {
    reinterpret_cast<void *(*)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool)>(image+0x7738a0),
    reinterpret_cast<void (*)(void *)>(image+0x773a40),reinterpret_cast<void (*)(void *,const void *,const void *)>(image+0x773214),
    reinterpret_cast<const void *(*)(const void *,const std::uint8_t *)>(image+0x1b1844),
    reinterpret_cast<unsigned (*)(const void *)>(image+0x7739e4),reinterpret_cast<unsigned (*)(const void *)>(image+0x773a04),
    reinterpret_cast<std::uint64_t (*)(const void *)>(image+0x1b7030)};
}
bool isSenderlessBattlePacket(const unsigned char *network,const void *packet,
    std::uintptr_t image,std::uint64_t local,std::uint32_t wire,const saomd::PhotonPacketIdentity &identity){
  if(local!=wire)return false;
  std::uintptr_t table=0;std::uint32_t sdkState=0;
  std::memcpy(&table,network,sizeof(table));
  std::memcpy(&sdkState,network+8+0x1b0,sizeof(sdkState));
  if(table!=image+0x1193bf8||sdkState!=15)return false;
  const auto type=reinterpret_cast<unsigned(*)(const void *)>(image+0x1b7028)(&packet);
  return identity.isOriginalSenderlessBattlePacket(packet,type);
}
}
extern "C" bool sao_private_photon_functions(std::uintptr_t image,saomd::PhotonFunctions *out) noexcept {
 if(!image||!out||!NSThread.isMainThread)return false;try{*out=photonFunctions(image);return true;}catch(...){return false;}
}
extern "C" std::uint64_t sao_adopt_prepared_photon_client(void *registry,const saomd::PhotonPreparedClients::Entry *observation,NSDictionary *identity,NSDictionary *owner,const void *api,std::uint64_t local,bool ownerVerified,bool nativeIdle) noexcept {
 if(!registry||!observation||!NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return 0;
 try{return static_cast<saomd::PhotonClientRoutes *>(registry)->adoptPrepared(*observation,SAOMultiplayerWireUserID(identity,owner),api,local,ownerVerified,nativeIdle).generation;}catch(...){return 0;}
}
extern "C" NSDictionary *sao_private_photon_functions_status(std::uintptr_t image){
 if(!image||!NSThread.isMainThread)return nil;
 NSMutableArray *checks=[NSMutableArray array];bool valid=true;
 for(const auto &pin:pins){bool match=std::memcmp(reinterpret_cast<void *>(image+pin.offset),pin.bytes,8)==0;valid=valid&&match;
  [checks addObject:@{@"offset":[NSString stringWithFormat:@"0x%llx",(unsigned long long)pin.offset],@"matches_original":@(match)}];}
 return @{@"matches_original":@(valid),@"checks":checks};
}
extern "C" void *sao_prepare_private_photon_route(NSDictionary *identity,NSDictionary *owner,
    std::uintptr_t image,bool town) noexcept {
  if(!image||!NSThread.isMainThread||![identity isKindOfClass:NSDictionary.class]||
    ![owner isKindOfClass:NSDictionary.class]||!SAOValidMultiplayerIdentity(identity,owner))return nullptr;
  try{
    return new saomd::PhotonRoute(photonFunctions(image),town?saomd::PhotonRoute::Kind::Town:saomd::PhotonRoute::Kind::Party,
      SAOMultiplayerWireUserID(identity,owner));
  }catch(...){return nullptr;}
}
extern "C" void sao_release_private_photon_route(void *handle) noexcept {
  // Destruction, like original SDK access, stays on the render/main thread.
  if(handle&&NSThread.isMainThread)delete static_cast<saomd::PhotonRoute *>(handle);
}
extern "C" void *sao_create_private_photon_clients(std::uintptr_t image) noexcept {
  if(!image||!NSThread.isMainThread)return nullptr;
  try{return new saomd::PhotonClientRoutes(photonFunctions(image),image);}catch(...){return nullptr;}
}
extern "C" bool sao_release_private_photon_clients(void *registry) noexcept {
  if(!registry||!NSThread.isMainThread)return false;
  auto *routes=static_cast<saomd::PhotonClientRoutes *>(registry);if(!routes->empty())return false;
  delete routes;return true;
}
extern "C" std::uint64_t sao_bind_private_photon_client(void *registry,void *client,void *listener,std::uintptr_t caller,
    NSDictionary *identity,NSDictionary *owner,bool town,bool wireIdentity,bool driver) noexcept {
  if(!registry||!NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return 0;
  try{
    auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);
    auto token=routes->bind(client,listener,caller,town?saomd::PhotonRoute::Kind::Town:saomd::PhotonRoute::Kind::Party,
      SAOMultiplayerWireUserID(identity,owner),wireIdentity,driver);
    // The image follows from the only permitted constructor return address.
    auto image=caller-0x10c798;auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();std::uint64_t local=0;
    if(api)std::memcpy(&local,static_cast<unsigned char *>(api)+0x80,8);
    if(!routes->bindNativeIdentity(token,api,local)){
      auto retiring=routes->originalDestructorEntered(client);routes->originalDestructorReturned(retiring);return 0;
    }
    return token.generation;
  }catch(...){return 0;}
}
extern "C" int sao_route_photon_constructor(void *registry,void *client,std::uint64_t generation,std::uintptr_t caller,void **app,void **version) noexcept {
  if(!registry||!app||!version||!NSThread.isMainThread)return -1;
  try{return static_cast<int>(static_cast<saomd::PhotonClientRoutes *>(registry)->constructor({client,generation},caller,*app,*version));}catch(...){return -1;}
}
extern "C" bool sao_observe_photon_constructor_return(void *registry,void *client,std::uint64_t generation) noexcept {
  if(!registry||!NSThread.isMainThread)return false;
  return static_cast<saomd::PhotonClientRoutes *>(registry)->constructorReturned({client,generation});
}
extern "C" int sao_route_photon_connect(void *registry,void *client,std::uintptr_t caller,saomd::PhotonRoute::ConnectArguments *args) noexcept {
  if(!registry||!args||!NSThread.isMainThread)return -1;
  try{return static_cast<int>(static_cast<saomd::PhotonClientRoutes *>(registry)->connect(client,caller,*args));}catch(...){return -1;}
}
extern "C" int sao_route_photon_region(void *registry,void *client,std::uintptr_t caller,void **region) noexcept {
  if(!registry||!region||!NSThread.isMainThread)return -1;
  try{return static_cast<int>(static_cast<saomd::PhotonClientRoutes *>(registry)->region(client,caller,*region));}catch(...){return -1;}
}
extern "C" bool sao_observe_photon_client_return(void *registry,void *client,std::uint64_t generation,int kind,std::int32_t result) noexcept {
  if(!registry||!NSThread.isMainThread)return false;auto *routes=static_cast<saomd::PhotonClientRoutes *>(registry);saomd::PhotonClientRoutes::Token token{client,generation};
  if(kind==0)return routes->connectReturned(token,result!=0); // actual SDK bool return
  if(kind==1)return routes->observedConnectReturn(token,result); // actual listener error code
  if(kind==2)return routes->observedDisconnectReturn(token);
  return false;
}
extern "C" bool sao_observe_photon_client_destructed(void *registry,void *client,std::uint64_t generation) noexcept {
  if(!registry||!NSThread.isMainThread)return false;
  return static_cast<saomd::PhotonClientRoutes *>(registry)->originalDestructorReturned({client,generation});
}
extern "C" std::uint64_t sao_observe_photon_client_destructing(void *registry,void *client,std::uintptr_t originalFunction) noexcept {
  if(!registry||!client||!NSThread.isMainThread)return 0;
  // Pin the COMMON destructor, reached by both native non-deleting and
  // deleting destructor wrappers. A disconnect/leave callback is not a death.
  auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);
  // Hook installation validates original bytes before grafting. At callback
  // entry those bytes may contain the graft, so compare the pinned address.
  if(!routes->isCommonDestructor(originalFunction))return 0;
  return routes->originalDestructorEntered(client).generation;
}
extern "C" int sao_translate_photon_owned_sender(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,void *packet,std::uintptr_t image) noexcept {
  if(!registry||!client||!packet||!image||!NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return -1;
  try{
    auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);
    if(!routes->isCommonDestructor(image+0x790a34))return -1; // same registered native image
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return -1;
    std::uint64_t local=0;std::memcpy(&local,static_cast<unsigned char *>(api)+0x80,8);
    auto wire=SAOMultiplayerWireUserID(identity,owner);
    if(!routes->ownsNativeIdentity({client,generation},api,local,wire))return -1;
    const auto *network=static_cast<const unsigned char *>(client)-8;
    if(network[0x298]!=5)return -1; // actual original game room state
    saomd::PhotonPacketIdentity packetIdentity(packetFunctions(image));
    if(isSenderlessBattlePacket(network,packet,image,local,wire,packetIdentity))return 0;
    return static_cast<int>(packetIdentity.translateOwnedSender(packet,local,wire));
  }catch(...){return -1;}
}
extern "C" int sao_translate_private_party_actor(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,std::uintptr_t image,std::uintptr_t function,
    std::uintptr_t caller,std::uint64_t observed,std::uint64_t *translated) noexcept {
  if(translated)*translated=observed;
  if(!translated||!registry||!client||!image||function!=image+0x10d8c8||caller!=image+0x38a9b0||
     !NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return -1;
  try{
    auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);
    if(!routes->isCommonDestructor(image+0x790a34))return -1;
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return -1;
    std::uint64_t local=0;std::memcpy(&local,static_cast<unsigned char *>(api)+0x80,8);
    auto wire=SAOMultiplayerWireUserID(identity,owner);
    if(!routes->ownsNativeIdentity({client,generation},api,local,wire))return -1;
    auto network=static_cast<const unsigned char *>(client)-8;std::uintptr_t table=0;std::memcpy(&table,network,8);
    if(table!=image+0x1193bf8||network[0x298]!=5)return -1;
    return static_cast<int>(saomd::PhotonActorIdentity::translate(local,wire,observed,*translated));
  }catch(...){return -1;}
}
extern "C" int sao_prepare_photon_incoming_packet(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,const void *packet,std::uintptr_t image,std::uintptr_t returnAddress,
    std::uint64_t actorUserID,std::uint64_t *translatedActorUserID,const void **translated,void **handle) noexcept {
  if(translated)*translated=nullptr;if(handle)*handle=nullptr;
  if(translatedActorUserID)*translatedActorUserID=actorUserID;
  if(!translated||!handle||!translatedActorUserID||!registry||!client||!packet||!image||returnAddress!=image+0x10d9cc||!NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return -1;
  try{
    auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);
    if(!routes->isCommonDestructor(image+0x790a34))return -1;
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return -1;
    std::uint64_t local=0;std::memcpy(&local,static_cast<unsigned char *>(api)+0x80,8);
    auto wire=SAOMultiplayerWireUserID(identity,owner);
    const auto *network=static_cast<const unsigned char *>(client)-8;
    if(!routes->ownsNativeIdentity({client,generation},api,local,wire)||network[0x298]!=5)return -1;
    auto objects=packetFunctions(image);const void *view=packet;const std::uint8_t key=2;auto field=objects.find(packet,&key);
    if(!field&&actorUserID>=100000000&&actorUserID<=INT32_MAX&&
       isSenderlessBattlePacket(network,packet,image,local,wire,saomd::PhotonPacketIdentity(objects))){
      *translated=packet;return 0;
    }
    if(!field||objects.type(field)!=0x6c||objects.dimensions(field)!=0)return -1;
    if(local!=wire&&local>=100000000&&local<=INT32_MAX)return -1;
    // The network actor mapping is independent of sender data in the packet.
    // A foreign actor must not obtain this account's local alias by naming it.
    auto sender=objects.sender(&view);if(sender==wire&&actorUserID!=wire)return -1;
    if(sender!=wire||local==wire){
      // Foreign packets are the common case in battle. Their SDK buffer stays
      // borrowed as-is; do not deep-copy it merely to discover it needs no alias.
      if(actorUserID==wire)*translatedActorUserID=local;*translated=packet;return 0;
    }
    saomd::PhotonTableFunctions tables{
      reinterpret_cast<void *(*)(void *,const void *)>(image+0x772f1c),reinterpret_cast<void (*)(void *)>(image+0x772e7c)};
    auto copy=std::make_unique<saomd::PhotonIncomingPacket>(tables,objects,packet,local,wire);
    auto decision=copy->decision();
    if(decision==saomd::PhotonPacketIdentity::Decision::Block)return -1;
    if(actorUserID==wire)*translatedActorUserID=local;
    if(decision!=saomd::PhotonPacketIdentity::Decision::Translated){*translated=packet;return 0;}
    *translated=copy->data();*handle=copy.release();return 1;
  }catch(...){return -1;}
}
extern "C" void sao_release_photon_incoming_packet(void *handle) noexcept {
  if(handle&&NSThread.isMainThread)delete static_cast<saomd::PhotonIncomingPacket *>(handle);
}
