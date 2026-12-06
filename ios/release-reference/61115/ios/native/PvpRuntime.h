#pragma once
#import <Foundation/Foundation.h>
#include <stdint.h>
@class SAOBackendClient;

#ifdef __cplusplus
extern "C" {
#endif
void sao_install_pvp_runtime(void *interceptor,uintptr_t image);
void sao_bind_pvp_backend(SAOBackendClient *client);
uint64_t sao_pvp_room_peer(const void *network, uint64_t local);
void sao_pvp_observe_room(const void *network, uint64_t local, BOOL sdkJoined);
void sao_pvp_room_disconnected(const void *network);
BOOL sao_pvp_is_battle_test_quest(uint32_t quest);
BOOL sao_pvp_is_battle_result_context(uintptr_t image);
NSDictionary *sao_pvp_runtime_status(void);
#ifdef __cplusplus
}
#include <functional>
#include <string>
namespace saomd { struct PhotonPeerTeam; }
bool sao_pvp_fetch_result(void *api, const std::function<void(void *,bool,const std::string &)> &reply);
void sao_pvp_remember_peer_team(const void *network, uint64_t local, const saomd::PhotonPeerTeam &team);
bool sao_pvp_completed_peer_team(const void *api, uint64_t local, uint64_t peer, saomd::PhotonPeerTeam &team);
#endif
