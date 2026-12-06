#include "PhotonPrelude.hpp"
#include "PhotonClientRouteService.hpp"
#include "frida-gum.h"
#include <array>
#include <memory>
#include <mutex>
namespace {
using Constructor=void *(*)(void *,void *,const void *,const void *,std::uint8_t,std::uint8_t,std::uint8_t);
using Connect=bool(*)(void *,const void *,const void *,const void *,std::uint8_t);
struct Prelude;
struct Tag {Prelude *runtime;bool destructor;};
struct Call {void *object;std::uint64_t generation;bool scoped;};
struct Prelude {
 GumInterceptor *gum;std::uintptr_t image;bool active=false;unsigned prepared=0,blocked=0,failures=0;
 std::recursive_mutex mutex;saomd::PhotonPreparedClients clients;struct Parent {void *object;bool town;};std::vector<Parent> parents;
 std::unique_ptr<saomd::PhotonConstructorConfiguration> town,party;
 Constructor constructor=nullptr;Connect connect=nullptr;
 std::array<GumInvocationListener *,2> listeners{};std::array<Tag,2> tags{};
 Prelude(GumInterceptor *g,std::uintptr_t i):gum(g),image(i),clients(i){}
 void detach(){
  gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x790650));gum_interceptor_revert(gum,reinterpret_cast<void *>(image+0x790dac));
  for(auto &listener:listeners)if(listener){gum_interceptor_detach(gum,listener);g_object_unref(listener);listener=nullptr;}
  active=false;
 }
};
Prelude *installed=nullptr;
Prelude *context(){auto c=gum_interceptor_get_current_invocation();return c?static_cast<Prelude *>(gum_invocation_context_get_replacement_data(c)):nullptr;}
void *construct(void *self,void *listener,const void *app,const void *version,std::uint8_t protocol,std::uint8_t serialization,std::uint8_t lobby){
 auto p=context();std::lock_guard<std::recursive_mutex> lock(p->mutex);auto c=gum_interceptor_get_current_invocation();auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(c));
 bool scoped=NSThread.isMainThread&&!p->parents.empty()&&p->parents.back().object==listener&&caller==p->image+0x10c798&&static_cast<unsigned char *>(self)==static_cast<unsigned char *>(listener)+8;
 std::uint64_t generation=0;
 if(scoped){
  bool configured=false;bool town=p->parents.back().town;
  try{
   auto &config=town?p->town:p->party;
   if(!config){saomd::PhotonFunctions f{};if(!sao_private_photon_functions(p->image,&f))throw std::runtime_error("SDK configuration unavailable");config=std::make_unique<saomd::PhotonConstructorConfiguration>(f,town);}
   app=config->app();version=config->version();configured=true;
  }catch(...){++p->failures;}
  generation=p->clients.begin(self,listener,caller,town,configured);
 }
 void *result=nullptr;try{result=p->constructor(self,listener,app,version,protocol,serialization,lobby);}catch(...){if(generation){auto retiring=p->clients.destroying(self);p->clients.destroyed(self,retiring);}throw;}
 if(generation&&p->clients.returned(self,generation,result==self))++p->prepared;
 return result;
}
bool connect(void *self,const void *auth,const void *name,const void *server,std::uint8_t type){
 auto p=context();std::lock_guard<std::recursive_mutex> lock(p->mutex);
 // Private config is public, but no socket may authenticate before the full
 // owned native profile/wire identity has been verified and handed over.
 if(p->clients.contains(self)){++p->blocked;return false;}
 return p->connect(self,auth,name,server,type);
}
void entered(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);auto p=tag->runtime;std::lock_guard<std::recursive_mutex> lock(p->mutex);auto call=static_cast<Call *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Call)));*call={};
 if(!NSThread.isMainThread)return;call->object=gum_invocation_context_get_nth_argument(ctx,0);
 if(tag->destructor){call->generation=p->clients.destroying(call->object);return;}
 auto caller=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx));
 if(caller!=p->image+0x384604&&caller!=p->image+0x36bd0)return;
 p->parents.push_back({call->object,caller==p->image+0x36bd0});call->scoped=true;
}
void left(GumInvocationContext *ctx,gpointer data){
 auto tag=static_cast<Tag *>(data);auto p=tag->runtime;std::lock_guard<std::recursive_mutex> lock(p->mutex);auto call=static_cast<Call *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Call)));
 if(tag->destructor){if(call->generation)p->clients.destroyed(call->object,call->generation);}
 else if(call->scoped&&!p->parents.empty()&&p->parents.back().object==call->object)p->parents.pop_back();
}
bool attach(Prelude *p){
 GumReplaceOptions opts{};opts.replacement_data=p;gpointer original=nullptr;
 if(gum_interceptor_replace(p->gum,reinterpret_cast<void *>(p->image+0x790650),reinterpret_cast<void *>(construct),&original,&opts)!=GUM_REPLACE_OK)return false;
 p->constructor=reinterpret_cast<Constructor>(original);original=nullptr;
 if(gum_interceptor_replace(p->gum,reinterpret_cast<void *>(p->image+0x790dac),reinterpret_cast<void *>(connect),&original,&opts)!=GUM_REPLACE_OK){p->detach();return false;}
 p->connect=reinterpret_cast<Connect>(original);
 const std::uintptr_t offsets[]={0x10c6e8,0x790a34};
 for(unsigned i=0;i<2;++i){p->tags[i]={p,i==1};p->listeners[i]=gum_make_call_listener(entered,left,&p->tags[i],nullptr);
  if(!p->listeners[i]||gum_interceptor_attach(p->gum,reinterpret_cast<void *>(p->image+offsets[i]),p->listeners[i],nullptr)!=GUM_ATTACH_OK){p->detach();return false;}}
 p->active=true;return p->constructor&&p->connect;
}
}
extern "C" BOOL sao_install_photon_prelude(void *gum,std::uintptr_t image){
 if(installed)return installed->active;if(!gum||!image||!NSThread.isMainThread)return NO;
 auto p=new Prelude(static_cast<GumInterceptor *>(gum),image);gum_interceptor_begin_transaction(p->gum);bool ok=attach(p);gum_interceptor_end_transaction(p->gum);
 if(!ok){delete p;return NO;}installed=p;return YES;
}
bool sao_suspend_photon_prelude(){if(!installed||!installed->active)return true;if(!NSThread.isMainThread||!installed->parents.empty())return false;installed->detach();return true;}
bool sao_resume_photon_prelude(){return !installed||installed->active||attach(installed);}
std::vector<saomd::PhotonPreparedClients::Entry> sao_prepared_photon_clients(){return installed&&NSThread.isMainThread?installed->clients.live():std::vector<saomd::PhotonPreparedClients::Entry>{};}
extern "C" NSDictionary *sao_photon_prelude_status(){return installed?@{@"active":@(installed->active),@"prepared_constructors":@(installed->prepared),@"pre_owner_connects_blocked":@(installed->blocked),@"configuration_failures":@(installed->failures),@"live_observations":@(installed->clients.live().size())}:@{@"active":@NO};}
