// Stock-iOS bootstrap: diagnostic by default. The separate private bundle
// installs fresh/same-owner startup hooks; Photon follows verified hydration.
#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#include "frida-gum.h"
#include <stdatomic.h>
#import "native/PrivateOnlineBootstrap.h"
#import "native/ExternalAssetRuntime.h"

static _Atomic unsigned long hits[2];
static int attach_results[2] = {-999, -999};
static GumInterceptor *interceptor;
static GumInvocationListener *listeners[2];
static NSArray *graft_summary;
static dispatch_source_t status_timer;

static NSArray *inspect_grafts(const struct mach_header_64 *mh) {
  NSMutableArray *summary = [NSMutableArray array];
  const uint8_t *command = (const uint8_t *)(mh + 1);
  intptr_t slide = 0;
  for (uint32_t i = 0; i < mh->ncmds; ++i) {
    const struct load_command *lc = (const struct load_command *)command;
    if (lc->cmd == LC_SEGMENT_64) {
      const struct segment_command_64 *segment = (const struct segment_command_64 *)command;
      if (strncmp(segment->segname, "__TEXT", 16) == 0)
        slide = (intptr_t)mh - segment->vmaddr;
      else if (strncmp(segment->segname, "__FRIDA_DATA", 12) == 0) {
        const uint8_t *header = (const uint8_t *)(segment->vmaddr + slide);
        uint32_t abi, count;
        memcpy(&abi, header, 4);
        memcpy(&count, header + 4, 4);
        NSMutableArray *offsets = [NSMutableArray array];
        if (abi == 1 && count <= 256 && 32 + count * 20 <= segment->vmsize) {
          for (uint32_t j = 0; j < count; ++j) {
            uint32_t offset;
            memcpy(&offset, header + 32 + j * 20, 4);
            [offsets addObject:[NSString stringWithFormat:@"0x%x", offset]];
          }
        }
        [summary addObject:@{@"abi": @(abi), @"hook_count": @(count),
                            @"ios_record_size": @20, @"hook_offsets": offsets}];
      }
    }
    command += lc->cmdsize;
  }
  return summary;
}

static void record_status(void) {
  @autoreleasepool {
    NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSDictionary *bootstrap=sao_private_online_bootstrap_status();
    NSDictionary *runtime=bootstrap[@"runtime"]?:@{};
    BOOL active=[bootstrap[@"startup_hooks_active"]boolValue];
    BOOL privateCandidate=NSBundle.mainBundle.infoDictionary[@"SAOMDPrivateOnline"]!=nil;
    BOOL loaded=[runtime[@"native_ownership_bound"]boolValue]&&[runtime[@"user_info_replies"]unsignedIntegerValue]>0;
    NSDictionary *status = @{
      @"candidate": (active||privateCandidate)?[NSString stringWithFormat:@"SAOMD-iOS-private-build-%@",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"unknown"]:@"SAOMD-iOS-hook-probe-2",
      @"external_resources": sao_external_assets_status(),
      @"profile_trace_revision": @"owned-coop-depart-v16",
      @"bundle_identifier": NSBundle.mainBundle.bundleIdentifier?:@"",
      @"app_build": NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"",
      @"mode": active?@"private-online-startup-hooks":(privateCandidate?@"private-online-blocked":@"diagnostic-only-no-online-account"),
      @"code_signing": @"required",
      @"startup_attach": @(attach_results[0]),
      @"town_attach": @(attach_results[1]),
      @"startup_calls": @(atomic_load(&hits[0])),
      @"town_calls": @(atomic_load(&hits[1])),
      @"graft_tables": graft_summary ?: @[],
      @"private_online_bootstrap":bootstrap,
      @"backend_connected": @(loaded),
      @"backend_connection_evidence":loaded?@"verified-owned-profile-response":@"none",
      // Ownership binding is not evidence of a saved formation mutation.
      @"native_account_ownership_bound": @([runtime[@"native_ownership_bound"]boolValue]),
      @"formation_mutation_tracking_available": @NO,
      @"existing_save_replaced":@NO
    };
    NSData *json = [NSJSONSerialization dataWithJSONObject:status options:NSJSONWritingPrettyPrinted error:nil];
    [json writeToFile:[documents stringByAppendingPathComponent:@"SAOMD-iOS-Diagnostics.json"] atomically:YES];
  }
}

void sao_record_bridge_diagnostics(void) {
  if (NSThread.isMainThread) record_status();
}

static void observe(GumInvocationContext *context, gpointer data) {
  (void) context;
  unsigned slot = (unsigned)(uintptr_t)data;
  if (atomic_fetch_add(&hits[slot], 1) == 0 || slot == 1) {
    dispatch_async(dispatch_get_main_queue(), ^{ record_status(); });
  }
}

__attribute__((constructor)) static void start_bridge(void) {
  @autoreleasepool {
    gum_process_set_code_signing_policy(GUM_CODE_SIGNING_REQUIRED);
    gum_init_embedded();
    interceptor = gum_interceptor_obtain();
    uintptr_t base = (uintptr_t)_dyld_get_image_header(0);
    graft_summary = inspect_grafts((const struct mach_header_64 *)base);
    sao_install_external_assets(interceptor,base);
    // Disabled for the existing diagnostic bundle. The private build checks
    // all27 grafts and observes an empty namespace BEFORE original startup.
    sao_bootstrap_private_online(interceptor,base,graft_summary);
    // Build609 RTTI-proven virtual slot98. Observation only: arguments, return
    // values, account identity, formations and original execution are untouched.
    const uintptr_t offsets[] = {0x32a320, 0x140858};
    gum_interceptor_begin_transaction(interceptor);
    for (unsigned i = 0; i != 2; ++i) {
      listeners[i] = gum_make_call_listener(observe, NULL, (gpointer)(uintptr_t)i, NULL);
      attach_results[i] = gum_interceptor_attach(interceptor, (gpointer)(base + offsets[i]), listeners[i], NULL);
    }
    gum_interceptor_end_transaction(interceptor);
    if([sao_private_online_bootstrap_status()[@"startup_hooks_active"]boolValue]){
      status_timer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_main_queue());
      if(status_timer){
        dispatch_source_set_timer(status_timer,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),5*NSEC_PER_SEC,NSEC_PER_SEC);
        dispatch_source_set_event_handler(status_timer,^{record_status();});dispatch_resume(status_timer);
      }
    }
    dispatch_async(dispatch_get_main_queue(), ^{ record_status(); });
  }
}
