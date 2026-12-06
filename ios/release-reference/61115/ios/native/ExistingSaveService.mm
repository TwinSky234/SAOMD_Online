#include "ExistingSaveService.hpp"
#include "NativeFormationData.hpp"
#include "NativeEquipmentData.hpp"
#include "NativeUserInfoData.hpp"
#include "NativeOwnedSaveData.hpp"
#import "../backend/SAOExistingSaveArchive.h"
extern "C" NSDictionary *sao_preserve_existing_save(std::uintptr_t image,NSString *enrollment,NSError **error) noexcept{
  if(!image||!NSThread.isMainThread)return nil;
  @try {try{
    NSString *domain=NSBundle.mainBundle.bundleIdentifier;if(!domain.length)return nil;
    // Original build609 UserDefault init bbb474 requests directory13 (Caches),
    // appends '/' and UserDefault.xml. Its normal getters use standard defaults;
    // bba954 migrates an old XML integer before returning the preferences value.
    NSString *cache=NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES).firstObject;
    NSString *support=NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES).firstObject;
    if(!cache||!support)return nil;
    // iOS may spell the sandbox through /var -> /private/var. Canonicalize
    // trusted system directory roots before appending our exact leaf names;
    // continue rejecting links at the save/archive paths themselves.
    cache=[NSURL fileURLWithPath:cache isDirectory:YES].URLByResolvingSymlinksInPath.path;
    support=[NSURL fileURLWithPath:support isDirectory:YES].URLByResolvingSymlinksInPath.path;
    NSURL *legacy=[NSURL fileURLWithPath:[cache stringByAppendingPathComponent:@"UserDefault.xml"]];
    __block BOOL sourceOK=YES;
    NSData *(^xml)(void)=^NSData *{
      NSFileManager *fm=NSFileManager.defaultManager;NSError *readError=nil;
      NSDictionary *attrs=[fm attributesOfItemAtPath:legacy.path error:&readError];
      if(!attrs){if(![readError.domain isEqual:NSCocoaErrorDomain]||(readError.code!=NSFileNoSuchFileError&&readError.code!=NSFileReadNoSuchFileError))sourceOK=NO;return nil;}
      if(![attrs[NSFileType]isEqual:NSFileTypeRegular]||[attrs fileSize]>16*1024*1024||
         ![legacy.URLByResolvingSymlinksInPath.path isEqual:legacy.URLByStandardizingPath.path]){sourceOK=NO;return nil;}
      NSData *bytes=[NSData dataWithContentsOfURL:legacy options:0 error:nil];if(!bytes)sourceOK=NO;return bytes;
    };
    auto archive=[[SAOExistingSaveArchive alloc]initWithDirectory:[NSURL fileURLWithPath:[support stringByAppendingPathComponent:@"SAOMDExistingSaveArchives"] isDirectory:YES]];
    NSDictionary *saved=[archive preserveEnrollment:enrollment domain:domain
      preferences:^NSDictionary *{return [NSUserDefaults.standardUserDefaults persistentDomainForName:domain]?:@{};}
      legacyXML:xml formation:^NSDictionary *{return sao_read_original_formation_witness(image);}
      equipment:^NSDictionary *{return sao_read_original_equipment_witness(image);}
      userInfo:^NSDictionary *{return sao_read_original_user_info_witness(image);}
      characters:^NSDictionary *{return sao_read_original_character_save_witness(image);}
      inventory:^NSDictionary *{return sao_read_original_inventory_witness(image);}
      tutorial:^NSDictionary *{return sao_read_original_tutorial_witness(image);}
      quests:^NSDictionary *{return sao_read_original_quest_witness(image);} error:error];
    return sourceOK?saved:nil;
  }catch(...){return nil;}}@catch(NSException *exception){return nil;}
}
