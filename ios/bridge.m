// AI-assisted stock-iOS hook bootstrap. Diagnostic only; no network or save writes.
#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#include "frida-gum.h"
#include <stdatomic.h>

static _Atomic unsigned long hits[2];
static int attach_results[2] = {-999, -999};
static GumInterceptor *interceptor;
static GumInvocationListener *listeners[2];

static void record_status(void) {
  @autoreleasepool {
    NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSDictionary *status = @{
      @"candidate": @"SAOMD-iOS-hook-probe-1",
      @"mode": @"diagnostic-only-no-online-account",
      @"code_signing": @"required",
      @"startup_attach": @(attach_results[0]),
      @"town_attach": @(attach_results[1]),
      @"startup_calls": @(atomic_load(&hits[0])),
      @"town_calls": @(atomic_load(&hits[1])),
      @"backend_connected": @NO,
      @"account_or_formation_changed_by_bridge": @NO
    };
    NSData *json = [NSJSONSerialization dataWithJSONObject:status options:NSJSONWritingPrettyPrinted error:nil];
    [json writeToFile:[documents stringByAppendingPathComponent:@"SAOMD-iOS-Diagnostics.json"] atomically:YES];
  }
}

static void observe(GumInvocationContext *context, gpointer data) {
  (void) context;
  unsigned slot = (unsigned)(uintptr_t)data;
  if (atomic_fetch_add(&hits[slot], 1) == 0) {
    dispatch_async(dispatch_get_main_queue(), ^{ record_status(); });
  }
}

__attribute__((constructor)) static void start_bridge(void) {
  @autoreleasepool {
    gum_process_set_code_signing_policy(GUM_CODE_SIGNING_REQUIRED);
    gum_init_embedded();
    interceptor = gum_interceptor_obtain();
    uintptr_t base = (uintptr_t)_dyld_get_image_header(0);
    // Build609 RTTI-proven virtual slot98. Observation only: arguments, return
    // values, account identity, formations and original execution are untouched.
    const uintptr_t offsets[] = {0x32a320, 0x140858};
    gum_interceptor_begin_transaction(interceptor);
    for (unsigned i = 0; i != 2; ++i) {
      listeners[i] = gum_make_call_listener(observe, NULL, (gpointer)(uintptr_t)i, NULL);
      attach_results[i] = gum_interceptor_attach(interceptor, (gpointer)(base + offsets[i]), listeners[i], NULL);
    }
    gum_interceptor_end_transaction(interceptor);
    dispatch_async(dispatch_get_main_queue(), ^{ record_status(); });
  }
}
