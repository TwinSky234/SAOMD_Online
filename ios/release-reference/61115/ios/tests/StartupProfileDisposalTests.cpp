#include "../native/StartupProfileDisposal.hpp"
#include <cstdio>
#include <cstdlib>
#include <vector>
using namespace saomd;
static unsigned checks;static std::vector<void *> released;static void *user;
static void require(bool ok){if(!ok)std::abort();++checks;}
static void release(void *p){require(p!=nullptr);released.push_back(p);}
static void destroyUser(void *p){require(p==user);}
static void clear(void *p,std::size_t offset){auto v=static_cast<unsigned char *>(p)+offset;
 for(auto at=scoutRead<std::uintptr_t>(v,0);at<scoutRead<std::uintptr_t>(v,8);at+=8)release(scoutRead<void *>(reinterpret_cast<void *>(at),0));}
static void parties(void *p){clear(p,0xf8);clear(p,0x110);}
static void equipment(void *p){clear(p,0x188);}
static void items(void *p){require(static_cast<unsigned char *>(p)[0xb98]==0);clear(p,0xc8);}
int main(){
 StartupProfileDisposal disposal{destroyUser,release,parties,equipment,items};
 alignas(8) unsigned char models[7][16]{};StartupProfileDisposal::Cleanup table[2]={nullptr,release};
 for(auto &model:models){auto ptr=table;std::memcpy(model,&ptr,8);}user=models[0];
 StartupUserAllView data;data.user=user;
 auto vector=[](std::uintptr_t *v,void **objects){v[0]=reinterpret_cast<std::uintptr_t>(objects);v[1]=v[2]=v[0]+8;};
 void *objects[6]={models[1],models[2],models[3],models[4],models[5],models[6]};
 std::uintptr_t *vectors[]={data.titles,data.parties,data.extraParties,data.characters,data.equipment,data.items};
 for(unsigned i=0;i<6;++i)vector(vectors[i],objects+i);
 std::uint32_t locks[2]={1,3};data.functionLocks[0]=reinterpret_cast<std::uintptr_t>(locks);data.functionLocks[1]=data.functionLocks[2]=data.functionLocks[0]+sizeof(locks);
 auto before=data;disposal(data);require(released.size()==7&&std::memcmp(&before,&data,sizeof(data))==0);
 require(released[0]==models[2]&&released[1]==models[3]&&released.back()==user);
 released.clear();objects[5]=objects[0];bool rejected=false;try{disposal(data);}catch(...){rejected=true;}require(rejected&&released.empty());
 objects[5]=models[6];data.functionLocks[1]++;rejected=false;try{disposal(data);}catch(...){rejected=true;}require(rejected&&released.empty());
 alignas(8) unsigned char api[0x1c0]{};
 require(startupProfilePayloadSeparateFromAPI(data,api));
 auto owned=user;std::memcpy(api+0x60,&owned,8);require(!startupProfilePayloadSeparateFromAPI(data,api));
 std::memset(api,0,sizeof(api));std::memcpy(api+0xe0,data.characters,24);require(!startupProfilePayloadSeparateFromAPI(data,api));
 require(!startupProfilePayloadSeparateFromAPI(data,nullptr));
 std::puts("PASS: rejected profile pointees released once; borrowed buffers and function-lock values retained; alias/malformed payload refused before disposal.");
}
