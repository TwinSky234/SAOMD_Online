#import <Foundation/Foundation.h>
#include <stdint.h>
@class SAOBackendClient;
#ifdef __cplusplus
extern "C" {
#endif
BOOL sao_present_public_notice_page(SAOBackendClient *client,void(^openEventScouts)(uint32_t));
BOOL sao_present_event_notice_page(uint32_t eventID, BOOL rewards);
BOOL sao_present_event_notice_with_ep_exchange(uint32_t eventID,SAOBackendClient *client,void(^openEventScouts)(uint32_t));
BOOL sao_present_event_ep_market(uint32_t eventID,SAOBackendClient *client);
BOOL sao_present_scout_details_page(NSString *document);
NSDictionary *sao_weapon_crystal_catalog(NSDictionary *reply,uint32_t event,NSString *owner);
BOOL sao_present_guild_ranking_document(NSString *document);
#ifdef __cplusplus
}
#endif
