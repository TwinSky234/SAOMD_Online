#include <stdint.h>
#ifdef __OBJC__
#import <Foundation/Foundation.h>
@class SAOStartupLedger;
#endif
#ifdef __cplusplus
extern "C" {
#endif
void sao_install_external_assets(void *interceptor,uintptr_t image);
#ifdef __OBJC__
NSDictionary *sao_external_assets_status(void);
void sao_bind_starter_resource_trace(SAOStartupLedger *ledger);
void sao_prepare_scout_resources(void (^completion)(BOOL ready));
BOOL sao_original_download_ui_resources_ready(void);
BOOL sao_gate_game_resources(void (^resume)(void));
BOOL sao_can_stage_first_install_resources(void);
BOOL sao_link_start_resources_ready(void);
BOOL sao_first_install_name_phase(void);
BOOL sao_finish_first_install_resources(void *scene);
void sao_finish_post_scout_resources(void *scene,NSString *owner);
BOOL sao_scout_resources_ready(void);
BOOL sao_original_pvp_selection_resources_ready(void);
BOOL sao_original_pvp_top_resources_ready(void);
BOOL sao_original_pvp_matching_resources_ready(void);
NSString *sao_original_startup_resource_path(NSString *logical);
NSString *sao_original_event_banner_path(NSString *logical);
BOOL sao_shadowy_castle_stage_ready(void);
BOOL sao_shadowy_castle_stage_bundled(void);
// Register the verified legacy guide animation before an original guide plays
// "tap". This loads UI resources only; it never writes tutorial/save state.
BOOL sao_prepare_original_touch_guide(uintptr_t image);
// Only the independently verified first-profile import calls this barrier.
// Returning accounts are not enrolled/reset by resource preparation.
void sao_prepare_fresh_startup_ui(SAOStartupLedger *ledger,NSString *owner,
    BOOL (^current)(void),void (^completion)(BOOL ready,NSError *error));
#endif
#ifdef __cplusplus
}
#endif
