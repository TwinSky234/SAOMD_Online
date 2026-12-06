#import "../backend/SAOBackendClient.h"
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
void *sao_install_gameplay_runtime(void *gum,uintptr_t image,SAOBackendClient *client,BOOL(^current)(void));
NSDictionary *sao_gameplay_runtime_status(void *runtime);
NSDictionary *sao_gameplay_quest_context(uint32_t quest);
BOOL sao_gameplay_delivery_pending(void);
NSDictionary *sao_gameplay_material_refresh_witness(void);
void sao_refresh_saved_gameplay_materials(NSArray *saved,NSDictionary *witness);
NSNumber *sao_gameplay_exchange_balance(void);
void sao_perform_gameplay_exchange(NSNumber *offer,SAOReply completion);
void sao_perform_weapon_crystal(NSDictionary *selection,NSArray *choices,NSString *owner,SAOReply completion);
void sao_settle_gameplay_quest(NSDictionary *row,SAOReply completion);
void sao_gameplay_prepare_treasure(NSDictionary *row,NSDictionary *receipt);
BOOL sao_commit_gameplay_profile(NSDictionary *profile);
BOOL sao_project_gameplay_result(void *result,uintptr_t image,NSDictionary *receipt);
NSArray<NSNumber *> *sao_native_quest_result_drops(const void *result,uintptr_t image);
#ifdef __cplusplus
}
#endif

#ifdef __cplusplus
#include <functional>
void sao_perform_gameplay_ability(uint32_t id,NSArray *nodes,std::function<void(NSDictionary *)> deliver,SAOReply completion);
#endif
