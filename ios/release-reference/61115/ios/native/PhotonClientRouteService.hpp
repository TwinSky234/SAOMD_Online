#pragma once
#import <Foundation/Foundation.h>
#include "PhotonClientRoutes.hpp"
extern "C" bool sao_private_photon_functions(std::uintptr_t image,saomd::PhotonFunctions *out) noexcept;
extern "C" std::uint64_t sao_adopt_prepared_photon_client(void *registry,const saomd::PhotonPreparedClients::Entry *observation,NSDictionary *identity,NSDictionary *owner,const void *api,std::uint64_t local,bool ownerVerified,bool nativeIdle) noexcept;
// All functions are render/main-thread only. No observer hook activates them.
extern "C" NSDictionary *sao_private_photon_functions_status(std::uintptr_t image);
extern "C" void *sao_create_private_photon_clients(std::uintptr_t image) noexcept;
extern "C" bool sao_release_private_photon_clients(void *registry) noexcept;
extern "C" std::uint64_t sao_bind_private_photon_client(void *registry,void *client,void *listener,std::uintptr_t caller,
    NSDictionary *identity,NSDictionary *owner,bool town,bool wireIdentityVerified,bool driverVerified) noexcept;
extern "C" int sao_route_photon_constructor(void *registry,void *client,std::uint64_t generation,std::uintptr_t caller,void **app,void **version) noexcept;
extern "C" bool sao_observe_photon_constructor_return(void *registry,void *client,std::uint64_t generation) noexcept;
extern "C" int sao_route_photon_connect(void *registry,void *client,std::uintptr_t caller,saomd::PhotonRoute::ConnectArguments *args) noexcept;
extern "C" int sao_route_photon_region(void *registry,void *client,std::uintptr_t caller,void **region) noexcept;
extern "C" bool sao_observe_photon_client_return(void *registry,void *client,std::uint64_t generation,int kind,std::int32_t result) noexcept;
extern "C" bool sao_observe_photon_client_destructed(void *registry,void *client,std::uint64_t generation) noexcept;
// Capture on common SDK destructor 0x790a34 entry, retire on THAT call's leave.
extern "C" std::uint64_t sao_observe_photon_client_destructing(void *registry,void *client,std::uintptr_t originalFunction) noexcept;
extern "C" int sao_translate_photon_owned_sender(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,void *packet,std::uintptr_t image) noexcept;
// On ORIGINAL NetworkLogic::userIDForActor return, ONLY caller38a9b0 inside
// PartyNetwork::joinRoomEventAction. Never rewrite a shared ID getter globally.
extern "C" int sao_translate_private_party_actor(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,std::uintptr_t image,std::uintptr_t function,
    std::uintptr_t caller,std::uint64_t observed,std::uint64_t *translated) noexcept;
// At MessageView constructor1b177c called from10d9c8 ONLY (return10d9cc).
// Its table is borrowed until original MessageView destructor1b178c RETURNS
// at10d9fc, not merely until constructor return. Keep/release handle accordingly.
extern "C" int sao_prepare_photon_incoming_packet(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,const void *packet,std::uintptr_t image,std::uintptr_t returnAddress,
    std::uint64_t actorUserID,std::uint64_t *translatedActorUserID,const void **translated,void **handle) noexcept;
extern "C" void sao_release_photon_incoming_packet(void *handle) noexcept;

// At actual PartyNetwork callback38545c only. This reads room property authority;
// it never turns an HTTP directory reservation into a native admission.
extern "C" int sao_prepare_private_party_properties(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,const void *properties,std::uintptr_t image,std::uintptr_t originalFunction,
    BOOL(^current)(void),const void **translated,void **handle,unsigned *ownSlot) noexcept;
extern "C" void sao_release_private_party_properties(void *handle) noexcept;
// At SDK Room::setCustomProperties, only caller3869b8 (native slot publisher).
// The original SDK room must equal Client::getCurrentlyJoinedRoom. Keep the
// private table alive through the actual synchronous SDK call's return.
extern "C" int sao_prepare_private_party_publish(void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,const void *sdkRoom,const void *properties,std::uintptr_t image,std::uintptr_t returnAddress,
    BOOL(^current)(void),const void **translated,void **handle,unsigned *ownSlot) noexcept;
