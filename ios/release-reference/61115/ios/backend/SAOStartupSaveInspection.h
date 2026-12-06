#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
#ifdef __cplusplus
extern "C" {
#endif
// Reads names/types only. Never removes, resets, migrates or exports save values.
NSDictionary *SAOInspectStartupSave(NSURL *documents,NSURL *support,NSURL *cache,NSDictionary *preferences,NSString *bundle);
#ifdef __cplusplus
}
#endif
NS_ASSUME_NONNULL_END
