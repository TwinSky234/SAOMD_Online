#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Local preservation only. This is deliberately separate from fresh enrollment.
// It neither registers a player nor restores/writes native preferences.
@interface SAOExistingSaveArchive : NSObject
- (instancetype)initWithDirectory:(NSURL *)directory;
- (nullable NSDictionary *)preserveEnrollment:(NSString *)enrollment
                                      domain:(NSString *)domain
                                 preferences:(NSDictionary *(^)(void))preferences
                                   legacyXML:(NSData *_Nullable(^)(void))legacyXML
                                   formation:(NSDictionary *_Nullable(^)(void))formation
                                   equipment:(NSDictionary *_Nullable(^)(void))equipment
                                    userInfo:(NSDictionary *_Nullable(^)(void))userInfo
                                  characters:(NSDictionary *_Nullable(^)(void))characters
                                   inventory:(NSDictionary *_Nullable(^)(void))inventory
                                   tutorial:(NSDictionary *_Nullable(^)(void))tutorial
                                     quests:(NSDictionary *_Nullable(^)(void))quests
                                       error:(NSError **)error;
- (nullable NSDictionary *)readEnrollment:(NSString *)enrollment error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
