/* Experimental native frame bridge. No accounts, packets, fake SDK state or rewards.
 * All game functions and owner/vtable addresses are supplied by the pinned adapter.
 */
#include <stdint.h>
#include <stdatomic.h>
#include <time.h>
#include <android/log.h>
#include <jni.h>
#define EXPORT __attribute__((visibility("default")))
typedef void (*render_fn)(void *, void *);
typedef void (*init_fn)(void *,void *,int,int);
typedef void (*update_fn)(void *, float);
typedef void (*enable_fn)(void *, unsigned char);
typedef void (*connect_fn)(void *);
typedef void *(*singleton_fn)(void);
typedef uint32_t (*quest_id_fn)(void *);
typedef void *(*quest_lookup_fn)(void *,uint32_t);
typedef int (*photon_state_fn)(void *);
typedef unsigned char (*photon_region_fn)(void *,const void *);
static photon_state_fn photon_state;
static photon_region_fn photon_region;
static const void *private_region;
static struct {uintptr_t owner,vtable;int selected,last_state;} photon_clients[4];
static singleton_fn get_context,get_master;
static quest_id_fn get_quest_id;
static quest_lookup_fn lookup_quest;
static render_fn original_render;
static init_fn original_init;
static render_fn original_pause,original_resume;
static init_fn original_surface_change;
typedef void (*touch_fn)(JNIEnv *,jclass,jint,jfloat,jfloat);
typedef void (*touches_fn)(JNIEnv *,jclass,jintArray,jfloatArray,jfloatArray);
typedef jboolean (*key_fn)(JNIEnv *,jclass,jint,jboolean);
typedef void (*text_fn)(JNIEnv *,jclass,jstring);
typedef jstring (*content_fn)(JNIEnv *,jclass);
static touch_fn original_touch_begin,original_touch_end;
static touches_fn original_touch_move,original_touch_cancel;
static key_fn original_key;
static text_fn original_insert;
static content_fn original_content;
static render_fn original_delete;
EXPORT int st_configure_renderer_input(touch_fn begin,touch_fn end,touches_fn move,
    touches_fn cancel,key_fn key,text_fn insert,content_fn content,render_fn delete_text) {
  if(!begin || !end || !move || !cancel || !key || !insert || !content || !delete_text || original_key)return 0;
  original_touch_begin=begin;original_touch_end=end;original_touch_move=move;original_touch_cancel=cancel;
  original_key=key;original_insert=insert;original_content=content;original_delete=delete_text;return 1;
}
/* Preserve JNI's floating-point ABI, references and return values verbatim.
 * No input contents or current-thread JNIEnv are retained by these wrappers. */
EXPORT void st_touch_begin(JNIEnv *env,jclass type,jint id,jfloat x,jfloat y) {
  if(original_touch_begin)original_touch_begin(env,type,id,x,y);
}
EXPORT void st_touch_end(JNIEnv *env,jclass type,jint id,jfloat x,jfloat y) {
  if(original_touch_end)original_touch_end(env,type,id,x,y);
}
EXPORT void st_touch_move(JNIEnv *env,jclass type,jintArray ids,jfloatArray x,jfloatArray y) {
  if(original_touch_move)original_touch_move(env,type,ids,x,y);
}
EXPORT void st_touch_cancel(JNIEnv *env,jclass type,jintArray ids,jfloatArray x,jfloatArray y) {
  if(original_touch_cancel)original_touch_cancel(env,type,ids,x,y);
}
EXPORT jboolean st_key(JNIEnv *env,jclass type,jint key,jboolean pressed) {
  return original_key?original_key(env,type,key,pressed):JNI_FALSE;
}
EXPORT void st_insert(JNIEnv *env,jclass type,jstring text) {
  if(original_insert)original_insert(env,type,text);
}
EXPORT jstring st_content(JNIEnv *env,jclass type) {
  return original_content?original_content(env,type):0;
}
EXPORT void st_delete(JNIEnv *env,jclass type) {
  if(original_delete)original_delete(env,type);
}
static update_fn party_update;
static enable_fn enable_network;
static connect_fn connect_network;
static uintptr_t expected_vtable;
static _Atomic(uintptr_t) owner;
static _Atomic(int) requested, pumping, configured, enabled;
static _Atomic(int) start_as_host;
static unsigned long frame, native_frames, original_seen;
static unsigned long seen_frame;
static int busy;
static void *last_render_env;
static struct timespec previous;
static void event(const char *message) {
  __android_log_write(ANDROID_LOG_INFO,"SAOMD_NATIVE_TICK",message);
}
EXPORT int st_configure_renderer_init(init_fn init) {
  if(!init || original_init)return 0;
  original_init=init;return 1;
}
EXPORT void st_init(void *env,void *type,int width,int height) {
  if(!original_init)return;
  event("jni-init-forward-enter");
  original_init(env,type,width,height);
  event("jni-init-forward-leave");
}
EXPORT int st_configure_renderer_lifecycle(render_fn pause,render_fn resume,init_fn surface) {
  if(!pause || !resume || !surface || original_pause)return 0;
  original_pause=pause;original_resume=resume;original_surface_change=surface;return 1;
}
EXPORT void st_pause(void *env,void *type) {
  if(!original_pause)return;
  event("jni-pause-forward-enter");original_pause(env,type);event("jni-pause-forward-leave");
}
EXPORT void st_resume(void *env,void *type) {
  if(!original_resume)return;
  event("jni-resume-forward-enter");original_resume(env,type);event("jni-resume-forward-leave");
}
EXPORT void st_surface_change(void *env,void *type,int width,int height) {
  if(!original_surface_change)return;
  event("jni-surface-forward-enter");original_surface_change(env,type,width,height);event("jni-surface-forward-leave");
}
/* Java validates the authenticated response. Only its public numeric mapping
 * crosses JNI; credentials, UUIDs and account/save objects remain unchanged. */
static _Atomic(uint64_t) authenticated_identity;
static _Atomic(int) identity_stage;
static uintptr_t *identity_record;
static uintptr_t *identity_api_global;
static uintptr_t identity_town_vtable;
EXPORT int st_configure_identity(uintptr_t *record,uintptr_t *api,const void *town_vtable) {
  if(!record || !api || !town_vtable || ((uintptr_t)record&7) ||
     ((uintptr_t)api&7) || identity_record)return 0;
  record[0]=record[1]=record[2]=0;
  identity_record=record;identity_api_global=api;identity_town_vtable=(uintptr_t)town_vtable;
  atomic_store(&identity_stage,1);event("identity-handoff-configured");return 1;
}
EXPORT int st_accept_identity(uint64_t numeric) {
  if(!identity_record || numeric<100000000 || numeric>2147483647)return 0;
  uint64_t previous=0;
  if(!atomic_compare_exchange_strong(&authenticated_identity,&previous,numeric) && previous!=numeric)return 0;
  event("authenticated-identity-callback-accepted");return 1;
}
EXPORT int st_identity_status(void) {return atomic_load(&identity_stage);}
EXPORT uint64_t st_identity_numeric(void) {return atomic_load(&authenticated_identity);}
EXPORT int st_publish_identity_if_ready(void) {
  if(!identity_record)return 0;
  if(atomic_load(&identity_stage)==5)return 1;
  uint64_t numeric=atomic_load(&authenticated_identity);
  if(!numeric)return 0;
  int town=0;
  for(unsigned i=0;i<4;i++)if(photon_clients[i].owner &&
    photon_clients[i].vtable==identity_town_vtable &&
    *(uintptr_t *)photon_clients[i].owner==identity_town_vtable){town=1;break;}
  if(!town){atomic_store(&identity_stage,2);return 0;}
  uintptr_t api=*identity_api_global;
  if(!api || (api&7)){atomic_store(&identity_stage,3);return 0;}
  uint64_t local=*(uint64_t *)(api+0x80);
  uintptr_t begin=*(uintptr_t *)(api+0xe0),end=*(uintptr_t *)(api+0xe8);
  if(!local || !begin || (begin&7) || end<=begin || end-begin>4096*8 || (end-begin)%8){
    atomic_store(&identity_stage,4);return 0;
  }
  for(uintptr_t at=begin;at<end;at+=8){
    uintptr_t row=*(uintptr_t *)at;
    if(!row || (row&7) || *(uint64_t *)(row+0x68)!=local){atomic_store(&identity_stage,4);return 0;}
  }
  identity_record[0]=identity_town_vtable;identity_record[1]=local;
  atomic_store_explicit((_Atomic(uint64_t) *)&identity_record[2],numeric,memory_order_release);
  atomic_store(&identity_stage,5);event("native-town-identity-published-after-scene-ready");return 1;
}
static jboolean accept_java_identity(JNIEnv *env,jclass type,jlong numeric) {
  (void)env;(void)type;return st_accept_identity((uint64_t)numeric)?JNI_TRUE:JNI_FALSE;
}
static int bind_identity(JNIEnv *env) {
  if(!identity_record)return 1;
  jclass type=(*env)->FindClass(env,"org/cocos2dx/lib/SaomdMultiplayerIdentity");
  if(!type){if((*env)->ExceptionCheck(env))(*env)->ExceptionClear(env);return 0;}
  JNINativeMethod method={"acceptValidatedIdentity","(J)Z",(void *)accept_java_identity};
  int ok=(*env)->RegisterNatives(env,type,&method,1)==JNI_OK;
  if((*env)->ExceptionCheck(env)){(*env)->ExceptionClear(env);ok=0;}
  (*env)->DeleteLocalRef(env,type);event(ok?"identity-jni-bound":"identity-jni-bind-failed");return ok;
}
static void (*original_stack_failure)(void);
static uintptr_t stack_game_base;
EXPORT void st_stack_failure(void) {
  uintptr_t caller=(uintptr_t)__builtin_return_address(0);
  __android_log_print(ANDROID_LOG_FATAL,"SAOMD_NATIVE_TICK",
    "native-stack-protector-failure returnRva=%lx",(unsigned long)(caller-stack_game_base));
  original_stack_failure();
  // The original terminating check remains mandatory even if a broken handler
  // unexpectedly returns. Never resume a function with a damaged stack.
  __builtin_trap();
}
EXPORT void *st_configure_stack_failure(void (*failure)(void),const void *base) {
  if(!failure || !base || original_stack_failure)return 0;
  original_stack_failure=failure;stack_game_base=(uintptr_t)base;
  return (void *)st_stack_failure;
}
EXPORT int st_configure_photon_region(photon_state_fn state,photon_region_fn select,const void *region) {
  if(!state || !select || !region || photon_state)return 0;
  photon_state=state;photon_region=select;private_region=region;return 1;
}
EXPORT int st_track_photon(void *candidate,const void *vtable) {
  if(!photon_state || !candidate || ((uintptr_t)candidate&7) || !vtable)return 0;
  for(unsigned i=0;i<4;i++)if(photon_clients[i].owner==(uintptr_t)candidate)return 1;
  for(unsigned i=0;i<4;i++)if(!photon_clients[i].owner){
    photon_clients[i].vtable=(uintptr_t)vtable;photon_clients[i].selected=0;
    photon_clients[i].last_state=-1;photon_clients[i].owner=(uintptr_t)candidate;return 1;
  }
  return 0;
}
static void select_private_regions(void) {
  if(!photon_state)return;
  for(unsigned i=0;i<4;i++){
    uintptr_t candidate=photon_clients[i].owner;
    if(!candidate || *(uintptr_t *)candidate!=photon_clients[i].vtable)continue;
    void *client=(void *)(candidate+8);
    int state=photon_state(client);
    if(state!=photon_clients[i].last_state){
      photon_clients[i].last_state=state;
      __android_log_print(ANDROID_LOG_INFO,"SAOMD_NATIVE_TICK","compiled-photon-state slot=%u value=%d",i,state);
    }
    if(state<3)photon_clients[i].selected=0;
    if(state==3 && !photon_clients[i].selected){
      photon_clients[i].selected=photon_region(client,private_region)!=0;
      if(photon_clients[i].selected)event("compiled-private-region-selected");
    }
  }
}
EXPORT int st_configure_passthrough(render_fn render) {
  if (!render || atomic_load(&configured)) return 0;
  original_render=render;
  atomic_store(&configured,1);event("passthrough-configured");return 1;
}

EXPORT int st_configure(render_fn render, update_fn update, enable_fn enable, connect_fn connect, const void *vtable) {
  if (!render || !update || !enable || !connect || !vtable || atomic_load(&configured)) return 0;
  original_render=render;party_update=update;enable_network=enable;
  connect_network=connect;
  expected_vtable=(uintptr_t)vtable;
  frame=native_frames=original_seen=seen_frame=0;
  atomic_store(&enabled,0);
  atomic_store(&configured,1);event("configured");return 1;
}
EXPORT int st_configure_quest_context(singleton_fn context,quest_id_fn quest,singleton_fn master,quest_lookup_fn lookup) {
  if (!context || !quest || !master || !lookup || get_context || atomic_load(&requested)) return 0;
  get_context=context;get_quest_id=quest;get_master=master;lookup_quest=lookup;return 1;
}
static int prepare_quest_context(uintptr_t current) {
  if (!get_context) return 1; /* Isolated ABI test / older experiment only. */
  void *context=get_context(),*master=get_master();
  if (!context || !master) return 0;
  uint32_t selected=get_quest_id((unsigned char *)context+0x1a0);
  if (!selected || selected>INT32_MAX || !lookup_quest(master,selected)) return 0;
  uint32_t *room_quest=(uint32_t *)(current+0x334);
  if (*room_quest && *room_quest!=selected) return 0;
  if (!*room_quest) {
    *room_quest=selected;
    __android_log_print(ANDROID_LOG_INFO,"SAOMD_NATIVE_TICK","missing-room-quest-initialized quest=%u",selected);
  }
  return 1;
}
EXPORT int st_request_role(void *candidate,int host) {
  if(host!=0 && host!=1)return 0;
  if (!party_update || !atomic_load(&configured) || !candidate || ((uintptr_t)candidate&7) ||
      *(uintptr_t *)candidate!=expected_vtable ||
      ((uintptr_t *)expected_vtable)[31]!=(uintptr_t)party_update) return 0;
  if (atomic_load(&owner) && atomic_load(&owner)!=(uintptr_t)candidate) return 0;
  atomic_store(&owner,(uintptr_t)candidate);
  atomic_store(&start_as_host,host);
  atomic_store(&requested,1);event(host?"co-op-host-request-accepted":"co-op-guest-request-accepted");return 1;
}
EXPORT int st_request(void *candidate) {return st_request_role(candidate,1);}
EXPORT void st_retire(void *candidate) {
  for(unsigned i=0;i<4;i++)if(photon_clients[i].owner==(uintptr_t)candidate)
    photon_clients[i].owner=0;
  if (atomic_load(&owner)==(uintptr_t)candidate) {
    atomic_store(&requested,0);atomic_store(&owner,0);atomic_store(&enabled,0);event("owner-retired");
  }
}
EXPORT void st_note_original_update(void *candidate) {
  if (!atomic_load(&pumping) && atomic_load(&owner)==(uintptr_t)candidate) {
    seen_frame=frame;original_seen++;
  }
}
EXPORT unsigned long st_native_frames(void) {return native_frames;}
EXPORT unsigned long st_original_updates(void) {return original_seen;}

EXPORT void st_frame(void *env, void *object) {
  render_fn render=original_render;
  if (!render || !atomic_load(&configured)) return;
  if(env!=last_render_env){
    event(last_render_env?"render-environment-changed":"render-environment-first");
    last_render_env=env;
  }
  if (busy) {render(env,object);return;}
  busy=1;frame++;
  struct timespec now;
  clock_gettime(CLOCK_MONOTONIC,&now);
  float dt=previous.tv_sec ? (float)(now.tv_sec-previous.tv_sec)+(float)(now.tv_nsec-previous.tv_nsec)*1e-9f : 1.0f/60.0f;
  previous=now;
  if (dt<0.001f) dt=0.001f;
  if (dt>0.1f) dt=0.1f;
  render(env,object);
  st_publish_identity_if_ready();
  select_private_regions();
  if (frame==1 || frame==60 || frame==300)
    __android_log_print(ANDROID_LOG_INFO,"SAOMD_NATIVE_TICK","render-forwarded frame=%lu",frame);
  uintptr_t current=atomic_load(&owner);
  if (atomic_load(&requested) && current && !(current&7) && *(uintptr_t *)current==expected_vtable &&
      ((uintptr_t *)expected_vtable)[31]==(uintptr_t)party_update) {
    if (!atomic_load(&enabled)) {
      if (!prepare_quest_context(current)) {
        atomic_store(&requested,0);event("room-quest-context-rejected");busy=0;return;
      }
      /* +0x321 chooses host versus guest in original c8c7f0/c996f0.
       * It does not control whether the update loop may run. */
      int host=atomic_load(&start_as_host);
      enable_network((void *)current,(unsigned char)host);atomic_store(&enabled,1);
      event(host?"native-party-role-host":"native-party-role-guest");
      event("before-original-connect");connect_network((void *)current);event("after-original-connect");
    }
    // Existing engine work wins; the bridge never performs a second update.
    if (seen_frame!=frame) {
      if (native_frames<4) event("before-original-party-update");
      atomic_store(&pumping,1);
      party_update((void *)current,dt);
      atomic_store(&pumping,0);
      native_frames++;
      if (native_frames<=4) event("after-original-party-update");
    }
  }
  busy=0;
}

static int bind_class(JNIEnv *env,jclass target) {
  if (!env || !target || !atomic_load(&configured)) return 0;
  JNINativeMethod methods[]={{"nativeRender","()V",(void *)st_frame},
    {"nativeInit","(II)V",(void *)st_init},
    {"nativeOnPause","()V",(void *)st_pause},{"nativeOnResume","()V",(void *)st_resume},
    {"nativeOnSurfaceChanged","(II)V",(void *)st_surface_change},
    {"nativeTouchesBegin","(IFF)V",(void *)st_touch_begin},
    {"nativeTouchesEnd","(IFF)V",(void *)st_touch_end},
    {"nativeTouchesMove","([I[F[F)V",(void *)st_touch_move},
    {"nativeTouchesCancel","([I[F[F)V",(void *)st_touch_cancel},
    {"nativeKeyEvent","(IZ)Z",(void *)st_key},
    {"nativeInsertText","(Ljava/lang/String;)V",(void *)st_insert},
    {"nativeGetContentText","()Ljava/lang/String;",(void *)st_content},
    {"nativeDeleteBackward","()V",(void *)st_delete}};
  if(original_key && (!original_pause || !original_init))return 0;
  if ((*env)->RegisterNatives(env,target,methods,original_key?13:original_pause?5:original_init?2:1)!=JNI_OK) {
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
    event("register-natives-failed");return 0;
  }
  event(original_key?"register-renderer-all-methods-success":original_pause?"register-renderer-lifecycle-success":original_init?"register-init-and-render-success":"register-natives-success");return 1;
}
EXPORT int st_bind_renderer(JNIEnv *env) {
  if (!env) return 0;
  if(!bind_identity(env))return 0;
  jclass target=(*env)->FindClass(env,"org/cocos2dx/lib/Cocos2dxRenderer");
  if (!target) {
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
    event("renderer-class-missing");return 0;
  }
  int result=bind_class(env,target);
  (*env)->DeleteLocalRef(env,target);return result;
}

#ifdef ST_SELF_TEST
static uintptr_t test_vtable[32];
static struct {uintptr_t vtable;unsigned char padding[0x4f8-sizeof(uintptr_t)];} test_owner;
static int renders,updates,enables,connects,failed,simulate_original;
static void *test_env=(void *)(uintptr_t)0x1234;
static void *test_object=(void *)(uintptr_t)0x5678;
static void test_render(void *env,void *object) {
  if(env!=test_env || object!=test_object)failed=1;
  renders++;
  if(simulate_original)st_note_original_update(&test_owner);
}
static void test_update(void *target,float dt) {
  if(target!=&test_owner || dt<0.001f || dt>0.1f)failed=1;
  updates++;
  // The instrumented game update must not count the bridge's call as an engine call.
  st_note_original_update(target);
}
static void test_enable(void *target,unsigned char value) {
  if(target!=&test_owner || value!=1)failed=1;
  enables++;
}
static void test_connect(void *target) {
  if(target!=&test_owner)failed=1;
  connects++;
}
static unsigned char test_context[0x1c8];
static uint32_t test_selected;
static int test_catalog_present;
static int test_photon_state_value,test_region_calls,test_state_reads;
static int test_photon_state(void *client) {
  if(client!=(unsigned char *)&test_owner+8)failed=1;
  test_state_reads++;return test_photon_state_value;
}
static unsigned char test_photon_region(void *client,const void *region) {
  if(client!=(unsigned char *)&test_owner+8 || region!=test_context)failed=1;
  test_region_calls++;return 1;
}
static void *test_get_context(void) {return test_context;}
static void *test_get_master(void) {return &test_catalog_present;}
static uint32_t test_get_quest(void *p) {
  if(p!=test_context+0x1a0)failed=1;
  return test_selected;
}
static void *test_lookup_quest(void *master,uint32_t quest) {
  if(master!=&test_catalog_present || quest!=test_selected)failed=1;
  return test_catalog_present?test_context:0;
}
JNIEXPORT jint JNICALL Java_com_saomd_nativeticktest_TestActivity_nativeSelfTest(JNIEnv *env,jclass type) {
  (void)env;(void)type;
  test_owner.vtable=(uintptr_t)&test_vtable;
  test_vtable[31]=(uintptr_t)test_update;
  if(!st_configure(test_render,test_update,test_enable,test_connect,&test_vtable))return 1;
  st_frame(test_env,test_object);
  if(updates || enables || connects || renders!=1)return 2;
  if(!st_request(&test_owner))return 3;
  st_frame(test_env,test_object);
  if(updates!=1 || enables!=1 || connects!=1 || failed || original_seen)return 4;
  simulate_original=1;st_frame(test_env,test_object);
  if(updates!=1 || enables!=1 || connects!=1 || original_seen!=1)return 5;
  st_retire(&test_owner);simulate_original=0;st_frame(test_env,test_object);
  if(updates!=1 || renders!=4 || failed)return 6;
  if(!st_request(&test_owner))return 7;
  st_frame(test_env,test_object);
  if(updates!=2 || enables!=2 || connects!=2 || failed)return 8;
  st_retire(&test_owner);
  if(!st_configure_quest_context(test_get_context,test_get_quest,test_get_master,test_lookup_quest))return 9;
  if(!st_request(&test_owner))return 10;
  st_frame(test_env,test_object); /* Missing selection must not connect. */
  if(updates!=2 || connects!=2 || failed)return 11;
  st_retire(&test_owner);test_selected=4202021;
  if(!st_request(&test_owner))return 12;
  st_frame(test_env,test_object); /* Unknown catalog row must not connect. */
  if(updates!=2 || connects!=2 || failed)return 13;
  st_retire(&test_owner);test_catalog_present=1;
  uint32_t *quest=(uint32_t *)((unsigned char *)&test_owner+0x334);
  if(!st_request(&test_owner))return 14;
  st_frame(test_env,test_object);
  if(updates!=3 || connects!=3 || *quest!=4202021 || failed)return 15;
  st_retire(&test_owner);*quest=123;
  if(!st_request(&test_owner))return 16;
  st_frame(test_env,test_object); /* Never overwrite a different initialized quest. */
  if(updates!=3 || connects!=3 || *quest!=123 || failed)return 17;
  st_retire(&test_owner);
  if(!st_configure_photon_region(test_photon_state,test_photon_region,test_context))return 18;
  if(!st_track_photon(&test_owner,&test_vtable))return 19;
  test_photon_state_value=3;st_frame(test_env,test_object);st_frame(test_env,test_object);
  if(test_region_calls!=1 || failed)return 20;
  test_photon_state_value=2;st_frame(test_env,test_object);
  test_photon_state_value=3;st_frame(test_env,test_object);
  if(test_region_calls!=2 || failed)return 21;
  st_retire(&test_owner);int previous_reads=test_state_reads;
  st_frame(test_env,test_object);
  if(test_state_reads!=previous_reads || failed)return 22;
  if(st_track_photon((unsigned char *)&test_owner+1,&test_vtable))return 23;
  event("PASS-native-frame-ABI-and-lifecycle");event("PASS-guarded-room-quest-context");
  event("PASS-compiled-region-reconnect-and-retirement");return 0;
}
static _Atomic(int) jni_renders,jni_failure;
static jclass jni_target;
static void jni_original_render(void *raw_env,void *raw_type) {
  JNIEnv *env=(JNIEnv *)raw_env;
  if (!env || !raw_type || !(*env)->IsSameObject(env,(jobject)raw_type,jni_target))
    atomic_store(&jni_failure,1);
  atomic_fetch_add(&jni_renders,1);
}
JNIEXPORT jint JNICALL Java_com_saomd_nativeticktest_TestActivity_nativeBindJniTest(JNIEnv *env,jclass type) {
  jni_target=(*env)->NewGlobalRef(env,type);
  if (!jni_target || !st_configure_passthrough(jni_original_render)) return 1;
  return bind_class(env,type)?0:2;
}
JNIEXPORT jint JNICALL Java_com_saomd_nativeticktest_TestActivity_nativeJniResult(JNIEnv *env,jclass type) {
  (void)env;(void)type;
  return !atomic_load(&jni_failure) && atomic_load(&jni_renders)==600 ? 0:1;
}
#endif
