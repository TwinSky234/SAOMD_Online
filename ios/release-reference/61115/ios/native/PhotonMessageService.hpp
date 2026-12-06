#pragma once
#include "PhotonClientRouteService.hpp"
extern "C" void *sao_create_photon_message_scopes() noexcept;
extern "C" bool sao_photon_message_scopes_empty(void *scopes) noexcept;
// Refuses to release while any original MessageView still borrows a buffer.
extern "C" bool sao_release_photon_message_scopes(void *scopes) noexcept;
extern "C" int sao_begin_photon_incoming_message(void *scopes,void *registry,void *client,std::uint64_t generation,
    NSDictionary *identity,NSDictionary *owner,void *view,const void *packet,std::uintptr_t image,std::uintptr_t caller,
    std::uint64_t actor,std::uint64_t *translatedActor,const void **translated,std::uint64_t *messageGeneration) noexcept;
extern "C" bool sao_observe_photon_message_constructed(void *scopes,void *view,std::uint64_t generation) noexcept;
extern "C" std::uint64_t sao_observe_photon_message_destructing(void *scopes,void *view,std::uintptr_t image,std::uintptr_t caller) noexcept;
extern "C" bool sao_observe_photon_message_destructed(void *scopes,void *view,std::uint64_t generation) noexcept;
