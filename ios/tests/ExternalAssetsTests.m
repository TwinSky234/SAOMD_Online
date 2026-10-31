#import "../backend/SAOExternalAssets.h"
#import <CommonCrypto/CommonDigest.h>
#include <stdio.h>
#include <stdlib.h>
static unsigned checks;static void require(BOOL ok){if(!ok){fprintf(stderr,"FAIL external assets %u\n",checks+1);abort();}++checks;}
static NSString *sha(NSData *d){unsigned char h[32];CC_SHA256(d.bytes,(CC_LONG)d.length,h);NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<32;++i)[s appendFormat:@"%02x",h[i]];return s;}
int main(){@autoreleasepool{
 NSFileManager *fm=NSFileManager.defaultManager;NSURL *temp=[[NSURL fileURLWithPath:[NSTemporaryDirectory()stringByAppendingPathComponent:NSUUID.UUID.UUIDString]isDirectory:YES]URLByResolvingSymlinksInPath];
 NSURL *bundle=[temp URLByAppendingPathComponent:@"Game.app"],*support=[temp URLByAppendingPathComponent:@"Support"],*root=[support URLByAppendingPathComponent:@"SAOMDResources/ios-v8-en-1"];
 [fm createDirectoryAtURL:[root URLByAppendingPathComponent:@"en/data"]withIntermediateDirectories:YES attributes:nil error:nil];
 NSData *content=[@"original game data" dataUsingEncoding:NSUTF8StringEncoding];NSURL *file=[root URLByAppendingPathComponent:@"en/data/test.bin"];
 [content writeToURL:file atomically:YES];NSDictionary *manifest=@{@"schema":@1,@"scope":@"original-ios-v8-static-resources",@"version":@"ios-v8-en-1",@"total_bytes":@(content.length),@"files":@[@{@"path":@"en/data/test.bin",@"bytes":@(content.length),@"sha256":sha(content)}]};
 NSData *data=[NSJSONSerialization dataWithJSONObject:manifest options:0 error:nil];NSString *pin=sha(data);
 require([[SAOExternalAssets alloc]initWithManifest:data expectedSHA:pin bundleRoot:bundle supportRoot:support]==nil);
 NSDictionary *receipt=@{@"manifest_sha256":pin,@"files":@1,@"bytes":@(content.length)};
 [[NSJSONSerialization dataWithJSONObject:receipt options:0 error:nil]writeToURL:[root URLByAppendingPathComponent:@"complete.json"]atomically:YES];
 require([[SAOExternalAssets alloc]initWithManifest:data expectedSHA:@"bad" bundleRoot:bundle supportRoot:support]==nil);
 SAOExternalAssets *cache=[[SAOExternalAssets alloc]initWithManifest:data expectedSHA:pin bundleRoot:bundle supportRoot:support];require(cache!=nil);
 require([[cache pathForName:@"en/data/test.bin"]isEqual:file.path]);require([[cache pathForName:@"data/test.bin"]isEqual:file.path]);
 require([[cache pathForName:[bundle.path stringByAppendingPathComponent:@"en/data/test.bin"]]isEqual:file.path]);
 require([[cache pathForName:file.path]isEqual:file.path]); // texture-atlas sibling absolute paths
 require([[cache pathForName:@"en/"]isEqual:[root URLByAppendingPathComponent:@"en"].path]);
 for(NSString *bad in @[@"../user_default",@"data/../test.bin",@"/private/elsewhere/test.bin",@"json/app_data/user_default",@"data/missing.bin",@"data\\test.bin"]){require([cache pathForName:bad]==nil);}
 require([cache status][@"verified_on_use"]&&[[cache status][@"verified_on_use"]isEqual:@1]);
 NSMutableData *corrupt=[content mutableCopy];((uint8_t *)corrupt.mutableBytes)[0]^=1;[corrupt writeToURL:file atomically:YES];
 require([cache pathForName:@"data/test.bin"]==nil);
 require(![cache verifyAllFiles]); // integrity preflight cannot approve a corrupt archive
 [content writeToURL:file atomically:YES];require([cache pathForName:@"data/test.bin"]!=nil);
 require([cache verifyAllFiles]);
 NSURL *outside=[temp URLByAppendingPathComponent:@"outside.bin"];[content writeToURL:outside atomically:YES];
 // Replacing a static asset with a symlink must not escape the pinned cache.
 [fm removeItemAtURL:file error:nil];[fm createSymbolicLinkAtURL:file withDestinationURL:outside error:nil];require([cache pathForName:@"data/test.bin"]==nil);
 require([[cache status][@"account_files_accessed"]isEqual:@NO]);
 printf("PASS: %u persistent resource path, completion receipt, content hash, relative/bundle name, directory, corruption, traversal and symlink rejection checks; no accounts or device.\n",checks);
}return 0;}
