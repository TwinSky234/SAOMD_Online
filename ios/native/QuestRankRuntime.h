#import "../backend/SAOBackendClient.h"
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
void *sao_install_quest_rank_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void));
void sao_observe_quest_rank_save(NSDictionary *value);
NSDictionary *sao_quest_rank_runtime_status(void *runtime);
BOOL sao_commit_quest_rank_profile(NSDictionary *reply);
#ifdef __cplusplus
}
#endif
