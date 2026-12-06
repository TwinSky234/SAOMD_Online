#import "../backend/SAOBackendClient.h"
#include <stdint.h>
#ifdef __cplusplus
#include <utility>
#include <vector>
std::vector<std::pair<uint32_t,uint32_t>> sao_verified_event_story_unlocks(void);
extern "C" {
#endif
void *sao_install_quest_rank_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void));
void sao_observe_quest_rank_save(NSDictionary *value);
NSDictionary *sao_quest_rank_runtime_status(void *runtime);
BOOL sao_commit_quest_rank_profile(NSDictionary *reply);
BOOL sao_apply_guild_castle_statuses(NSArray *statuses);
BOOL sao_open_guild_ranking_page(uint32_t event);
BOOL sao_guild_castle_gear_locked(uint32_t character,uint32_t equipment);
NSArray<NSNumber *> *sao_guild_castle_locked_characters(uint32_t event);
void sao_project_guild_castle_selection(void);
#ifdef __cplusplus
}
#endif
