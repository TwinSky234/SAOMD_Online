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
typedef void (*tutorial_snapshot_fn)(void *);
static tutorial_snapshot_fn restore_tutorial_snapshot;
EXPORT int sl_configure_tutorial_snapshot(tutorial_snapshot_fn original) {
    if(!original || restore_tutorial_snapshot)return 0;
    restore_tutorial_snapshot=original;return 1;
}
EXPORT void sl_restore_tutorial_snapshot(void *manager) {
    if(!restore_tutorial_snapshot)return;
    /* Town's offline user/all response contains no tutorial rows. It is not
     * authoritative over the original callbacks' locally completed guides.
     * The original consumer clears all flags before reading those empty rows.
     * Ignore only this empty snapshot for the authenticated fresh profile. */
    if(manager && atomic_load_explicit(&fresh_eligible,memory_order_acquire) &&
       atomic_load_explicit(&root_ready,memory_order_acquire) &&
       *(const uintptr_t *)((const char *)manager+0x28)==(uintptr_t)manager+0x30){
        __android_log_write(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN",
            "empty offline tutorial snapshot ignored; original callback state retained");
        return;
    }
    restore_tutorial_snapshot(manager);
}
/* DummyDriver fetchTutorialAll initializes its response vector inside the
 * per-type loop. With tutorials enabled this discards every earlier row.
 * Preserve the accumulator after iteration 1 for authenticated fresh players;
 * never synthesize a clear flag or change an existing profile's behavior. */
EXPORT void sl_init_tutorial_vector(uintptr_t *header,unsigned int iteration) {
    if(iteration<=1 || !atomic_load_explicit(&fresh_eligible,memory_order_acquire) ||
       !atomic_load_explicit(&root_ready,memory_order_acquire)){
        header[0]=0;header[1]=0;header[2]=0;
    }
}
static char resource_root[512];
static struct {uintptr_t capacity,length;const char *text;} root_string;
typedef void *(*files_fn)(void);
typedef void (*search_fn)(void *,const void *,unsigned char);
static files_fn get_files;
static search_fn add_search;
static unsigned int path_added;
static files_fn name_factory;
EXPORT const void *sl_secondary_party_vector(const void *vector) {
    static const uintptr_t empty[3]={0,0,0};
    if(!vector && atomic_load_explicit(&fresh_eligible,memory_order_acquire) &&
       atomic_load_explicit(&root_ready,memory_order_acquire)){
        __android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","fresh party response: absent secondary vector represented as empty");
        return empty;
    }
    return vector;
}
typedef void *(*lookup_fn)(void *,const void *);
typedef unsigned char (*loaded_fn)(void *);
typedef void (*load_manifest_fn)(void *,const void *);
static lookup_fn lookup_master;
static loaded_fn manifest_loaded;
static load_manifest_fn load_manifest;
EXPORT int sl_configure_asset_diagnostics(lookup_fn lookup,loaded_fn loaded,load_manifest_fn load) {
    if(!lookup || !loaded || !load || lookup_master)return 0;
    lookup_master=lookup;manifest_loaded=loaded;load_manifest=load;return 1;
}
EXPORT void sl_load_manifest(void *manifest,const void *filename) {
    if(!load_manifest)return;
    if(atomic_load_explicit(&fresh_eligible,memory_order_acquire) &&
       atomic_load_explicit(&root_ready,memory_order_acquire) && get_files){
        const uintptr_t *words=(const uintptr_t *)filename;
        unsigned int first=*(const unsigned char *)filename;
        uintptr_t n=first&1?words[1]:first>>1;
        const char *text=first&1?(const char *)words[2]:(const char *)filename+1;
        void *files=get_files();
        if(!files){load_manifest(manifest,filename);return;}
        typedef unsigned char (*exists_fn)(void *,const void *);
        exists_fn exists=(exists_fn)((uintptr_t **)files)[0][0xe8/sizeof(uintptr_t)];
        unsigned char present=exists(files,filename);
        if(n<=180)__android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","local manifest request=%.*s exists=%u",(int)n,text,(unsigned int)present);
        if(!present && ((n==16 && !memcmp(text,"project.manifest",16)) ||
                       (n==19 && !memcmp(text,"en/project.manifest",19)))){
            static const char suffix[]="/project.manifest";
            char absolute[sizeof(resource_root)+sizeof(suffix)];
            memcpy(absolute,resource_root,root_string.length);
            memcpy(absolute+root_string.length,suffix,sizeof(suffix));
            struct {uintptr_t capacity,length;const char *text;} path={sizeof(absolute)|1u,root_string.length+sizeof(suffix)-1,absolute};
            if(exists(files,&path)){
                load_manifest(manifest,&path);
                __android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","original manifest reader used private fallback");
                return;
            }
        }
    }
    load_manifest(manifest,filename);
}
EXPORT void *sl_lookup_master(void *manager,const void *key) {
    if(!lookup_master)return 0;
    void *row=lookup_master(manager,key);
    if(atomic_load_explicit(&fresh_eligible,memory_order_acquire))
        __android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","asset master row found=%u",row!=0);
    return row;
}
EXPORT unsigned char sl_manifest_loaded(void *manifest) {
    if(!manifest_loaded)return 0;
    unsigned char loaded=manifest_loaded(manifest);
    if(atomic_load_explicit(&fresh_eligible,memory_order_acquire))
        __android_log_print(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","original local manifest loaded=%u",(unsigned int)loaded);
    return loaded;
}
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

/* Request/response handoff only. Credentials remain inside Java; callbacks run
 * on the original Cocos GL thread, never a polling/render JavaScript loop. */
static JavaVM *tutorial_vm;
static jclass tutorial_class;
static jmethodID tutorial_request;
typedef void (*tutorial_response_fn)(unsigned int,const char *);
static tutorial_response_fn tutorial_response;
EXPORT int sl_configure_tutorial_response(tutorial_response_fn callback) {
    if(!callback || tutorial_response)return 0;
    tutorial_response=callback;return 1;
}
JNIEXPORT jboolean JNICALL Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativeTutorialBind(JNIEnv *env,jclass type) {
    if(!atomic_load_explicit(&fresh_eligible,memory_order_acquire))return JNI_FALSE;
    if(tutorial_class)return JNI_TRUE;
    JavaVM *vm=0;if((*env)->GetJavaVM(env,&vm)!=JNI_OK)return JNI_FALSE;
    jmethodID request=(*env)->GetStaticMethodID(env,type,"requestTutorialFromNative","(I)Z");
    if((*env)->ExceptionCheck(env)){(*env)->ExceptionClear(env);return JNI_FALSE;}
    if(!request)return JNI_FALSE;
    tutorial_class=(jclass)(*env)->NewGlobalRef(env,type);
    if(!tutorial_class)return JNI_FALSE;
    tutorial_vm=vm;tutorial_request=request;
    __android_log_write(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","tutorial Java request method bound");return JNI_TRUE;
}
EXPORT int sl_request_tutorial(unsigned int operation) {
    if(!tutorial_vm || !tutorial_class || !tutorial_response || (operation!=1&&operation!=2) ||
       !atomic_load_explicit(&fresh_eligible,memory_order_acquire))return 0;
    __android_log_write(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","tutorial request acquiring current JNI environment");
    JNIEnv *env=0;if((*tutorial_vm)->GetEnv(tutorial_vm,(void **)&env,JNI_VERSION_1_6)!=JNI_OK)return 0;
    __android_log_write(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","tutorial request calling Java worker scheduler");
    jvalue argument;argument.i=(jint)operation;
    jboolean accepted=(*env)->CallStaticBooleanMethodA(env,tutorial_class,tutorial_request,&argument);
    if((*env)->ExceptionCheck(env)){(*env)->ExceptionClear(env);return 0;}
    __android_log_write(ANDROID_LOG_INFO,"SAOMD_FIRST_LOGIN","tutorial request Java scheduler returned");
    return accepted==JNI_TRUE;
}
JNIEXPORT void JNICALL Java_org_cocos2dx_lib_SaomdOriginalFirstLogin_nativeTutorialResponse(JNIEnv *env,jclass type,jint operation,jstring payload) {
    (void)type;
    if(!payload || !tutorial_response || !atomic_load_explicit(&fresh_eligible,memory_order_acquire))return;
    jsize size=(*env)->GetStringUTFLength(env,payload);if(size<1 || size>65536)return;
    const char *text=(*env)->GetStringUTFChars(env,payload,0);if(!text)return;
    tutorial_response((unsigned int)operation,text);
    (*env)->ReleaseStringUTFChars(env,payload,text);
}

EXPORT const char *sl_tutorial_resource_root(void) {
    if(!atomic_load_explicit(&fresh_eligible,memory_order_acquire)||!atomic_load_explicit(&root_ready,memory_order_acquire))return 0;
    return resource_root;
}
