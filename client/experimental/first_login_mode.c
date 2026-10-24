/* Pinned startup callsites select tutorial, manifest and asset URL behavior.
 * Default behavior is the original constant offline=true. Java publishes true
 * only after its persisted fresh-install/account proof has been verified.
 * No player IDs, saves, formations or rendering callbacks are changed.
 */
#include <stdatomic.h>
#include <jni.h>
#include <stdint.h>
#include <string.h>
#include <android/log.h>
#define EXPORT __attribute__((visibility("default")))
static _Atomic unsigned int fresh_eligible;
static _Atomic unsigned int root_ready;
static char resource_root[512];
static struct {uintptr_t capacity,length;const char *text;} root_string;
typedef void *(*files_fn)(void);
typedef void (*search_fn)(void *,const void *,unsigned char);
static files_fn get_files;
static search_fn add_search;
static unsigned int path_added;
static files_fn name_factory;
/* Public resource URL only. No account token is sent to asset storage. The
 * caller supplies the original URL for every existing/ineligible profile. */
EXPORT const char *sl_asset_base(const char *original) {
    static const char cloud[]="https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-original-assets/assets/";
    if(atomic_load_explicit(&fresh_eligible,memory_order_acquire) &&
       atomic_load_explicit(&root_ready,memory_order_acquire) && get_files && add_search)
        return cloud;
    return original;
}
EXPORT int sl_configure_name_factory(files_fn factory) {
    if(!factory || name_factory)return 0;
    name_factory=factory;return 1;
}
EXPORT void *sl_create_name(void) {
    if(!name_factory)return 0;
    if(atomic_load_explicit(&fresh_eligible,memory_order_acquire) &&
       atomic_load_explicit(&root_ready,memory_order_acquire) && get_files){
        void *files=get_files();
        if(files)add_search(files,&root_string,1);
    }
    return name_factory();
}

EXPORT int sl_configure_asset_paths(files_fn files,search_fn search) {
    if(!files || !search || get_files)return 0;
    get_files=files;add_search=search;return 1;
}

JNIEXPORT void JNICALL
Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishResourceRoot(
        JNIEnv *env,jclass type,jstring root) {
    (void)type;
    if(!root || atomic_load_explicit(&root_ready,memory_order_acquire))return;
    jsize size=(*env)->GetStringUTFLength(env,root);
    if(size<1 || size>=(jsize)sizeof(resource_root))return;
    const char *text=(*env)->GetStringUTFChars(env,root,0);
    if(!text)return;
    memcpy(resource_root,text,(size_t)size);resource_root[size]=0;
    (*env)->ReleaseStringUTFChars(env,root,text);
    root_string.capacity=sizeof(resource_root)|1u;
    root_string.length=(uintptr_t)size;root_string.text=resource_root;
    atomic_store_explicit(&root_ready,1,memory_order_release);
}

JNIEXPORT void JNICALL
Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativePublishEligibility(
        JNIEnv *env,jclass type,jboolean eligible) {
    (void)env;(void)type;
    atomic_store_explicit(&fresh_eligible,eligible==JNI_TRUE,memory_order_release);
}

EXPORT unsigned int sl_tutorial_mode(void *unused) {
    (void)unused;
    if(!atomic_load_explicit(&fresh_eligible,memory_order_acquire))return 1;
    if(!get_files || !atomic_load_explicit(&root_ready,memory_order_acquire))return 1;
    if(!path_added){
        void *files=get_files();if(!files)return 1;
        add_search(files,&root_string,1);path_added=1;
        typedef unsigned char (*exists_fn)(void *,const void *);
        exists_fn exists=(exists_fn)((uintptr_t **)files)[0][0xe8/sizeof(uintptr_t)];
        static const char layout[]="ui/name_input/name_input_s.csb";
        char absolute[sizeof(resource_root)+sizeof(layout)+1];
        memcpy(absolute,resource_root,root_string.length);
        absolute[root_string.length]='/';
        memcpy(absolute+root_string.length+1,layout,sizeof(layout));
        struct {uintptr_t capacity,length;const char *text;} relative_name={sizeof(layout)|1u,sizeof(layout)-1,layout},
            absolute_name={sizeof(absolute)|1u,root_string.length+sizeof(layout),absolute};
        unsigned int relative_exists=exists(files,&relative_name);
        unsigned int absolute_exists=exists(files,&absolute_name);
        __android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","fresh UI lookup logical=%u absolute=%u",relative_exists,absolute_exists);
    }
    return 0;
}
