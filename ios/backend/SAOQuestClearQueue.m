#import "SAOQuestClearQueue.h"
#import "SAORequestContract.h"
#import <TargetConditionals.h>
static NSError *queueFailure(void){return [NSError errorWithDomain:@"org.saomd.quest-clear-queue" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Saved quest completion needs recovery"}];}
@implementation SAOQuestClearQueue {NSURL *_directory,*_file;NSString *_owner;}
- (instancetype)initWithDirectory:(NSURL *)directory owner:(NSString *)owner {
 if(!directory.isFileURL||![owner isKindOfClass:NSString.class]||[owner rangeOfString:@"^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$" options:NSRegularExpressionSearch].location==NSNotFound)return nil;
 if((self=[super init])){_directory=[directory copy];_owner=[owner copy];_file=[directory URLByAppendingPathComponent:[owner stringByAppendingString:@".json"]];}return self;
}
- (NSMutableDictionary *)read:(NSError **)error {
 if(![NSFileManager.defaultManager fileExistsAtPath:_file.path])return [@{@"schema":@1,@"player_id":_owner,@"pending":[NSMutableArray array],@"completed":[NSMutableArray array]}mutableCopy];
 NSDictionary *attr=[NSFileManager.defaultManager attributesOfItemAtPath:_file.path error:error];
 if(![attr[NSFileType]isEqual:NSFileTypeRegular]||[attr[NSFileSize]unsignedLongLongValue]>1048576){if(error)*error=queueFailure();return nil;}
 NSData *data=[NSData dataWithContentsOfURL:_file options:0 error:error];id state=data?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:error]:nil;
 BOOL valid=[state isKindOfClass:NSMutableDictionary.class]&&[state[@"schema"]isEqual:@1]&&[state[@"player_id"]isEqual:_owner]&&[state[@"pending"]isKindOfClass:NSMutableArray.class]&&[state[@"completed"]isKindOfClass:NSMutableArray.class];
 NSMutableSet *seen=[NSMutableSet set];
 if(valid)for(NSString *kind in @[@"pending",@"completed"]){NSArray *rows=state[kind];if(rows.count>1000){valid=NO;break;}
  for(id row in rows){if(![row isKindOfClass:NSDictionary.class]||!SAOValidMutation(@"/saomd-api/v1/story/clear",row)){valid=NO;break;}
   NSData *key=[NSJSONSerialization dataWithJSONObject:row options:NSJSONWritingSortedKeys error:nil];if(!key||[seen containsObject:key]){valid=NO;break;}[seen addObject:key];}
 }
 if(!valid){if(error)*error=queueFailure();return nil;}return state;
}
- (BOOL)write:(NSDictionary *)state error:(NSError **)error {
 NSData *bytes=[NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingSortedKeys error:error];
 if(!bytes||bytes.length>1048576||![NSFileManager.defaultManager createDirectoryAtURL:_directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error])return NO;
 NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IOS
 options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
 if(![bytes writeToURL:_file options:options error:error]||![NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:_file.path error:error])return NO;
 [_file setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return YES;
}
- (BOOL)enqueue:(NSDictionary *)selection error:(NSError **)error {
 if(!SAOValidMutation(@"/saomd-api/v1/story/clear",selection)){if(error)*error=queueFailure();return NO;}
 NSDictionary *frozen=[NSJSONSerialization JSONObjectWithData:[NSJSONSerialization dataWithJSONObject:selection options:0 error:nil] options:0 error:nil];
 NSMutableDictionary *state=[self read:error];if(!state||!frozen)return NO;
 if([state[@"pending"]containsObject:frozen]||[state[@"completed"]containsObject:frozen])return YES;
 if([state[@"pending"]count]>=1000){if(error)*error=queueFailure();return NO;}
 [state[@"pending"]addObject:frozen];return [self write:state error:error];
}
- (NSDictionary *)head:(NSError **)error {return [[self read:error][@"pending"]firstObject];}
- (NSArray<NSDictionary *> *)completed:(NSError **)error {return [[self read:error][@"completed"]copy];}
- (BOOL)completeHead:(NSDictionary *)selection error:(NSError **)error {
 NSMutableDictionary *state=[self read:error];if(!state)return NO;
 if([state[@"completed"]containsObject:selection])return YES;
 if(![[state[@"pending"]firstObject]isEqual:selection]||[state[@"completed"]count]>=1000){if(error)*error=queueFailure();return NO;}
 [state[@"completed"]addObject:selection];[state[@"pending"]removeObjectAtIndex:0];return [self write:state error:error];
}
@end
