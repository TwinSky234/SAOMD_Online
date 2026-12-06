#include "PhotonClientRouteService.hpp"
#include "PhotonMessageService.hpp"
#include "PhotonMessageScopes.hpp"
#include <cstring>
extern "C" void *sao_create_photon_message_scopes() noexcept {
  if(!NSThread.isMainThread)return nullptr;
  try{return new saomd::PhotonMessageScopes([](void *p){sao_release_photon_incoming_packet(p);});}catch(...){return nullptr;}
}
extern "C" bool sao_photon_message_scopes_empty(void *scopes) noexcept {
  return scopes&&NSThread.isMainThread&&static_cast<saomd::PhotonMessageScopes *>(scopes)->empty();
}
extern "C" bool sao_release_photon_message_scopes(void *scopes) noexcept {
  if(!scopes||!NSThread.isMainThread)return false;auto state=static_cast<saomd::PhotonMessageScopes *>(scopes);
  if(!state->empty())return false;delete state;return true;
}
// At the mapped constructor ENTRY, retain a translated table under the actual
// destination MessageView. A loop reuses that address after each destructor.
extern "C" int sao_begin_photon_incoming_message(void *scopes,void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,void *view,const void *packet,std::uintptr_t image,std::uintptr_t caller,
    std::uint64_t actor,std::uint64_t *translatedActor,const void **translated,std::uint64_t *messageGeneration) noexcept {
  if(messageGeneration)*messageGeneration=0;
  if(!scopes||!view||!messageGeneration||!NSThread.isMainThread)return -1;
  void *handle=nullptr;int result=sao_prepare_photon_incoming_packet(registry,client,generation,identity,owner,packet,image,caller,actor,translatedActor,translated,&handle);
  if(result!=1)return result;
  try{
    auto token=static_cast<saomd::PhotonMessageScopes *>(scopes)->begin(view,handle,*translated,*translatedActor);
    if(token.generation){*messageGeneration=token.generation;return 1;}
  }catch(...){}
  sao_release_photon_incoming_packet(handle);*translated=nullptr;*translatedActor=actor;return -1;
}
extern "C" bool sao_observe_photon_message_constructed(void *scopes,void *view,std::uint64_t generation) noexcept {
  if(!scopes||!view||!generation||!NSThread.isMainThread)return false;
  const void *packet=nullptr;std::uint64_t actor=0;std::uint8_t owns=0;
  std::memcpy(&packet,view,8);std::memcpy(&owns,static_cast<unsigned char *>(view)+8,1);std::memcpy(&actor,static_cast<unsigned char *>(view)+16,8);
  return static_cast<saomd::PhotonMessageScopes *>(scopes)->constructed({view,generation},packet,actor,owns!=0);
}
extern "C" std::uint64_t sao_observe_photon_message_destructing(void *scopes,void *view,std::uintptr_t image,std::uintptr_t caller) noexcept {
  if(!scopes||!view||!image||caller!=image+0x10d9fc||!NSThread.isMainThread)return 0;
  return static_cast<saomd::PhotonMessageScopes *>(scopes)->destructorEntered(view).generation;
}
extern "C" bool sao_observe_photon_message_destructed(void *scopes,void *view,std::uint64_t generation) noexcept {
  if(!scopes||!view||!generation||!NSThread.isMainThread)return false;
  return static_cast<saomd::PhotonMessageScopes *>(scopes)->destructorReturned({view,generation});
}
