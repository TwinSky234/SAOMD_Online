#import <Foundation/Foundation.h>
#import "../backend/SAOBackendClient.h"
#import "../backend/SAOStartupLedger.h"
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
// Explicit activation by the fresh startup coordinator, after profile hydration
// and DRIVER binding. This first runtime requires native GameApi UID == owned
// wire UID, so original packets already carry that same identity. An offline
// alias1 may NOT enable it: the broader native battle/actor identity bootstrap
// is not established merely by installing scoped packet lifetime hooks.
// ready must recheck that same native owner/profile/driver binding.
// All required offsets must already be grafted; failed installation rolls back.
// Constructors/scene observers never invoke this function on their own.
void *sao_install_photon_runtime(void *interceptor,uintptr_t image,SAOBackendClient *client,
    SAOStartupLedger *ledger,NSDictionary *identity,NSDictionary *ownedProfile,NSArray *characterMapping,BOOL(^ready)(void));
BOOL sao_uninstall_photon_runtime(void *runtime);
// Same-owner authenticated refresh after completed native Scout/profile
// hydration, outside a co-op room. Never writes native characters/formations.
BOOL sao_refresh_photon_runtime_profile(void *runtime,NSDictionary *ownedProfile,NSArray *characterMapping);
NSDictionary *sao_photon_runtime_status(void *runtime);
// Bounded install diagnostics only: stage/offset/result, no account values.
NSDictionary *sao_photon_runtime_install_status(void);
NSString *sao_guild_coop_session(uint32_t nativePartyNumber);
BOOL sao_prepare_guild_castle_formation(uint32_t quest);
BOOL sao_is_guild_castle_formation(const void *api,const void *party);
BOOL sao_can_edit_guild_castle_formation(void);
void sao_publish_guild_castle_formation(void);
int sao_saved_floor_formation(const void *api,uint32_t *sixSlots);
NSArray<NSNumber *> *sao_guild_castle_battle_members(uint32_t quest);
NSDictionary *sao_guild_castle_invite_context(uint32_t event);
uint32_t sao_guild_castle_invite_event(void);
BOOL sao_load_castle_invite_profiles(NSArray<NSNumber *> *members, void (^completion)(BOOL));
#ifdef __cplusplus
}
#endif
