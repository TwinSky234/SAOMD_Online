#import "../backend/SAOCoopContract.h"
#include "PhotonRoute.hpp"
#include <cstring>
// INACTIVE: no graft listener dispatches this factory or calls the SDK yet.
// The caller must hold the result through its original constructor/connect
// calls and release it only after the original client retires.
extern "C" void *sao_prepare_private_photon_route(NSDictionary *identity,NSDictionary *owner,
    std::uintptr_t image,bool town) noexcept {
  if(!image||!NSThread.isMainThread||![identity isKindOfClass:NSDictionary.class]||
    ![owner isKindOfClass:NSDictionary.class]||!SAOValidMultiplayerIdentity(identity,owner))return nullptr;
  try{
    // Runtime prefixes supplement the whole-image build609 check at activation.
    struct Pin {std::uintptr_t offset;unsigned char bytes[8];};
    const Pin pins[]={
      {0x77b67c,{0xf8,0x5f,0xbc,0xa9,0xf6,0x57,0x01,0xa9}},
      {0x77b7e4,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}},
      {0x7a08b4,{0xf6,0x57,0xbd,0xa9,0xf4,0x4f,0x01,0xa9}},
      {0x7a0e74,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}},
      {0x7a0a68,{0xf4,0x4f,0xbe,0xa9,0xfd,0x7b,0x01,0xa9}}};
    for(const auto &pin:pins)if(std::memcmp(reinterpret_cast<void *>(image+pin.offset),pin.bytes,8))return nullptr;
    saomd::PhotonFunctions functions{
      reinterpret_cast<void *(*)(void *,const char32_t *)>(image+0x77b67c),
      reinterpret_cast<void(*)(void *)>(image+0x77b7e4),
      reinterpret_cast<void *(*)(void *)>(image+0x7a08b4),
      reinterpret_cast<void(*)(void *)>(image+0x7a0e74),
      reinterpret_cast<void *(*)(void *,const void *)>(image+0x7a0a68)};
    return new saomd::PhotonRoute(functions,town?saomd::PhotonRoute::Kind::Town:saomd::PhotonRoute::Kind::Party,
      [identity[@"native_user_id"] unsignedIntValue]);
  }catch(...){return nullptr;}
}
extern "C" void sao_release_private_photon_route(void *handle) noexcept {
  // Destruction, like original SDK access, stays on the render/main thread.
  if(handle&&NSThread.isMainThread)delete static_cast<saomd::PhotonRoute *>(handle);
}
