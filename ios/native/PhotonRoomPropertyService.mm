#include "PhotonClientRouteService.hpp"
#include "PhotonRoomProperties.hpp"
#import "../backend/SAOCoopContract.h"
#include <memory>
// Inactive until the PartyNetwork property-callback hook is dispatched. Keep
// the returned handle until that ORIGINAL synchronous callback returns.
extern "C" int sao_prepare_private_party_properties(void *registry,void *client,std::uint64_t generation,
 NSDictionary *identity,NSDictionary *owner,const void *properties,std::uintptr_t image,std::uintptr_t originalFunction,
 BOOL(^current)(void),const void **translated,void **handle,unsigned *ownSlot) noexcept {
 if(translated)*translated=nullptr;if(handle)*handle=nullptr;if(ownSlot)*ownSlot=0;
 if(!registry||!client||!properties||!image||originalFunction!=image+0x38545c||!current||!translated||!handle||!ownSlot||!NSThread.isMainThread||!SAOValidMultiplayerIdentity(identity,owner))return -1;
 try{
  auto routes=static_cast<saomd::PhotonClientRoutes *>(registry);if(!routes->isCommonDestructor(image+0x790a34)||!current())return -1;
  auto network=static_cast<const unsigned char *>(client)-8;std::uintptr_t table=0;std::memcpy(&table,network,8);
  if(table!=image+0x1193bf8||network[0x298]!=5)return -1;
  auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)return -1;
  std::uint64_t local=0;std::memcpy(&local,static_cast<unsigned char *>(api)+0x80,8);auto wire=[identity[@"native_user_id"]unsignedIntValue];
  if(!routes->ownsNativeIdentity({client,generation},api,local,wire))return -1;
  saomd::PhotonTableFunctions tables{reinterpret_cast<void *(*)(void *,const void *)>(image+0x772f1c),reinterpret_cast<void (*)(void *)>(image+0x772e7c)};
  saomd::PhotonRoomFunctions functions{reinterpret_cast<saomd::PhotonRoomKey(*)(const char *)>(image+0x7766f8),reinterpret_cast<void (*)(void *)>(image+0x773ccc),
   reinterpret_cast<void *(*)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool)>(image+0x7738a0),reinterpret_cast<void (*)(void *)>(image+0x773a40),
   reinterpret_cast<void (*)(void *,const void *,const void *)>(image+0x773214),reinterpret_cast<const void *(*)(const void *,const char *const *)>(image+0x385608),
   reinterpret_cast<const std::uint64_t *(*)(const void *)>(image+0x10d630)};
  auto copy=std::make_unique<saomd::PhotonRoomProperties>(tables,functions,properties,local,wire,saomd::PhotonRoomProperties::Direction::Incoming);
  auto decision=copy->decision();if(decision==saomd::PhotonRoomProperties::Decision::Block||!current())return -1;
  *ownSlot=copy->ownSlot();
  if(decision!=saomd::PhotonRoomProperties::Decision::Translated){*translated=properties;return 0;}
  *translated=copy->data();*handle=copy.release();return 1;
 }catch(...){return -1;}
}
extern "C" void sao_release_private_party_properties(void *handle) noexcept {
 if(handle&&NSThread.isMainThread)delete static_cast<saomd::PhotonRoomProperties *>(handle);
}
