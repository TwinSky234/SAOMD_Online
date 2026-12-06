#include "../native/PhotonRoute.hpp"
#include "../native/PhotonClientRoutes.hpp"
#include "../native/OwnedWalletDisplay.hpp"
#include "../native/PhotonDiagnosticText.hpp"
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <algorithm>
#include <new>
static unsigned checks,strings,auths;static void require(bool b){if(!b)std::abort();++checks;}
// Test only the wrapper's lifetime/arguments. The original constructors and
// deep-copy setter have their own ARM64 test, not these synthetic functions.
struct String {std::uintptr_t table=1;char32_t *text=nullptr;std::uint32_t capacity=0,length=0;};
static_assert(sizeof(String)==24);
static void *construct(void *p,const char32_t *wide){auto *s=new(p)String;std::size_t n=0;while(wide[n])++n;
  s->text=new char32_t[n+1];std::copy(wide,wide+n+1,s->text);s->length=s->capacity=n;++strings;return p;}
static void destroy(void *p){auto *s=static_cast<String *>(p);delete[] s->text;s->text=nullptr;--strings;}
static void *constructAuth(void *p){for(auto offset:{16,72,96})construct(static_cast<unsigned char *>(p)+offset,U"");
  static_cast<unsigned char *>(p)[8]=255;++auths;return p;}
static void destroyAuth(void *p){for(auto offset:{16,72,96})destroy(static_cast<unsigned char *>(p)+offset);--auths;}
static void *setUser(void *p,const void *s){auto *target=static_cast<unsigned char *>(p)+96;destroy(target);construct(target,static_cast<const String *>(s)->text);return p;}
static std::u32string text(void *p){return static_cast<String *>(p)->text;}
int main(){saomd::PhotonFunctions f{construct,destroy,constructAuth,destroyAuth,setUser};
 {char32_t message[]=U"Invalid operation";String s;s.text=message;s.capacity=64;s.length=17;
  require(saomd::originalPhotonErrorText(&s)=="Invalid operation");
  s.length=65;require(saomd::originalPhotonErrorText(&s).empty());s.length=513;s.capacity=600;require(saomd::originalPhotonErrorText(&s).empty());
  s.length=0;s.capacity=0;s.text=nullptr;require(saomd::originalPhotonErrorText(&s).empty());require(saomd::originalPhotonErrorText(nullptr).empty());}
  for(auto id:{0u,1u,99999999u,2147483648u}){bool stopped=false;try{saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Town,id);}catch(const std::invalid_argument&){stopped=true;}
    require(stopped&&strings==0&&auths==0);}
  {
    saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Town,123456789);
    auto ctor=route.constructorArguments();require(text(ctor.appId)==U"9b037705-051b-4962-bb0a-0b18097520db");
    require(text(ctor.appVersion)==U"saomd-p44869-private-town-dev-v4");
    auto connect=route.connectArguments();require(connect.serverType==0&&text(connect.nameServer)==U"ns.photonengine.io:5058");
    require(text(connect.nickname)==U"123456789"&&text(route.region())==U"asia");
    auto *auth=static_cast<unsigned char *>(connect.authentication);require(auth[8]==255);
    require(text(auth+16).empty()&&text(auth+72).empty());require(text(auth+96)==U"123456789");
    require(static_cast<String *>(connect.nickname)->text!=reinterpret_cast<String *>(auth+96)->text);
    require(strings==8&&auths==1);
  }
  require(strings==0&&auths==0);
  {
    using Routes=saomd::PhotonClientRoutes;using D=Routes::Decision;using P=Routes::Phase;
    const std::uintptr_t image=0x100000000;
    alignas(8) unsigned char town[4096]{},party[4096]{};
    Routes routes(f,image);require(routes.empty());
    for(auto proof:{0,1}){bool stopped=false;
      try{routes.bind(town+8,town,image+0x10c798,saomd::PhotonRoute::Kind::Town,123456789,proof==1,false);}catch(const std::invalid_argument&){stopped=true;}
      require(stopped&&strings==0&&auths==0);
    }
    auto townToken=routes.bind(town+8,town,image+0x10c798,saomd::PhotonRoute::Kind::Town,123456789,true,true);
    auto partyToken=routes.bind(party+8,party,image+0x10c798,saomd::PhotonRoute::Kind::Party,123456790,true,true);
    int api,otherApi;require(routes.bindNativeIdentity(townToken,&api,1));require(routes.bindNativeIdentity(partyToken,&api,0));
    require(!routes.bindNativeIdentity(townToken,&api,1)&&!routes.ownsNativeIdentity(townToken,&api,1,123456789));
    require(strings==16&&auths==2&&!routes.empty());
    void *app=nullptr,*version=nullptr;
    require(routes.constructor(townToken,image+0x10c798,app,version)==D::Rewrite&&text(version)==U"saomd-p44869-private-town-dev-v4");
    require(routes.constructor(partyToken,image+0x10c798,app,version)==D::Rewrite&&text(version)==U"saomd-p44869-private-dev-v1");
    require(routes.constructorReturned(townToken)&&routes.constructorReturned(partyToken));
    require(!routes.constructorReturned(townToken));
    saomd::PhotonRoute::ConnectArguments args{nullptr,nullptr,nullptr,99};
    require(routes.connect(town+8,image+1,args)==D::PassThrough&&args.serverType==99);
    require(routes.connect(town+8,image+0x10ca38,args)==D::Rewrite&&args.serverType==0&&text(args.nickname)==U"123456789");
    require(routes.phase(townToken)==P::Connecting);
    require(routes.connect(town+8,image+0x10ca38,args)==D::Block);
    require(routes.connectReturned(townToken,true)&&routes.phase(townToken)==P::Connecting);
    require(routes.observedConnectReturn(townToken,0)&&routes.phase(townToken)==P::Connected);
    require(routes.ownsNativeIdentity(townToken,&api,1,123456789));
    require(!routes.ownsNativeIdentity(townToken,&otherApi,1,123456789)&&!routes.ownsNativeIdentity(townToken,&api,2,123456789)&&!routes.ownsNativeIdentity(townToken,&api,1,123456790));
    require(!routes.observedConnectReturn(townToken,0));
    void *region=nullptr;require(routes.region(town+8,image+0x10ce04,region)==D::Rewrite&&text(region)==U"asia");
    require(routes.observedDisconnectReturn(townToken)&&routes.phase(townToken)==P::Disconnected);
    require(routes.connect(town+8,image+0x10caf4,args)==D::Rewrite);
    require(routes.connectReturned(townToken,false)&&routes.phase(townToken)==P::Failed);
    // A failed pre-connect team publication must not leave Connecting stuck.
    require(routes.connect(town+8,image+0x10caf4,args)==D::Rewrite);
    require(routes.connectReturned(townToken,false)&&routes.phase(townToken)==P::Failed);
    require(routes.connect(party+8,image+0x10caf4,args)==D::Rewrite&&text(args.nickname)==U"123456790");
    require(!routes.originalDestructorReturned(townToken));
    auto retiring=routes.originalDestructorEntered(town+8);require(retiring.generation==townToken.generation&&strings==16&&auths==2);
    require(routes.phase(retiring)==P::Destroying&&routes.originalDestructorEntered(town+8).generation==0);
    require(!routes.ownsNativeIdentity(retiring,&api,1,123456789));
    require(routes.connect(town+8,image+0x10ca38,args)==D::Block);
    require(routes.region(town+8,image+0x10ce04,region)==D::Block);
    require(!routes.observedDisconnectReturn(retiring)&&!routes.observedConnectReturn(retiring,0));
    require(routes.originalDestructorReturned(retiring)&&strings==8&&auths==1);
    auto next=routes.bind(town+8,town,image+0x10c798,saomd::PhotonRoute::Kind::Town,123456789,true,true);
    require(next.generation!=townToken.generation&&!routes.originalDestructorReturned(townToken));
    require(!routes.observedDisconnectReturn(townToken));
    require(routes.originalDestructorEntered(town+8).generation==next.generation);
    require(routes.originalDestructorEntered(party+8).generation==partyToken.generation);
    require(routes.originalDestructorReturned(next)&&routes.originalDestructorReturned(partyToken)&&routes.empty());
  }
  require(strings==0&&auths==0);
  {saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Party,2147483647);
    require(text(route.constructorArguments().appVersion)==U"saomd-p44869-private-dev-v1");require(text(route.connectArguments().nickname)==U"2147483647");}
  require(strings==0&&auths==0);
  {
    const std::uintptr_t image=0x100000000;alignas(8) unsigned char memory[1024]{};int api;
    saomd::PhotonPreparedClients observed(image);
    for(unsigned state=0;state<256;++state)for(unsigned sdk=0;sdk<32;++sdk)for(bool empty:{false,true})
      require(saomd::preparedPhotonIdle(state,sdk,empty)==((state==1||state==9)&&sdk==0&&empty));
    require(!observed.begin(memory+16,memory,image+0x10c798,false,true));
    require(!observed.begin(memory+8,memory,image+1,false,true));
    auto generation=observed.begin(memory+8,memory,image+0x10c798,false,true);require(generation&&observed.contains(memory+8));
    require(!observed.begin(memory+8,memory,image+0x10c798,false,true));
    require(!observed.returned(memory+8,generation+1,true));require(observed.returned(memory+8,generation,true));
    auto entry=observed.live().at(0);saomd::PhotonClientRoutes routes(f,image);
    for(unsigned rejection=0;rejection<7;++rejection){auto invalid=entry;bool verified=true,idle=true;std::uint64_t local=123456789;
      if(rejection==0)verified=false;if(rejection==1)idle=false;if(rejection==2)invalid.configured=false;
      if(rejection==3)invalid.returned=false;if(rejection==4)invalid.destroying=true;if(rejection==5)invalid.image+=4;if(rejection==6)++local;
      bool stopped=false;try{routes.adoptPrepared(invalid,123456789,&api,local,verified,idle);}catch(const std::invalid_argument&){stopped=true;}require(stopped&&routes.empty());
    }
    auto token=routes.adoptPrepared(entry,123456789,&api,123456789,true,true);
    require(routes.phase(token)==saomd::PhotonClientRoutes::Phase::Constructed);
    saomd::PhotonRoute::ConnectArguments args{};
    require(routes.connect(memory+8,image+0x10ca38,args)==saomd::PhotonClientRoutes::Decision::Rewrite);
    require(text(args.nickname)==U"123456789"&&!routes.discardUnactivated());
    require(routes.connectReturned(token,false));
    auto retiring=routes.originalDestructorEntered(memory+8);require(routes.originalDestructorReturned(retiring));
    auto dead=observed.destroying(memory+8);require(dead==generation&&observed.live().empty());
    require(!observed.destroyed(memory+8,dead+1));require(observed.destroyed(memory+8,dead));
    auto replacement=observed.begin(memory+8,memory,image+0x10c798,true,true);require(replacement>generation);
    require(!observed.returned(memory+8,generation,true));require(observed.returned(memory+8,replacement,true));
    auto next=routes.adoptPrepared(observed.live().at(0),123456789,&api,123456789,true,true);
    require(routes.phase(next)==saomd::PhotonClientRoutes::Phase::Constructed&&routes.discardUnactivated()&&routes.empty());
    {saomd::PhotonConstructorConfiguration config(f,false);require(strings==2&&auths==0);require(text(config.version())==U"saomd-p44869-private-dev-v1");}
    require(strings==0&&auths==0);
    require(saomd::ownedQuestChapterCaller(image,image+0x4c017c));
    require(!saomd::ownedQuestChapterCaller(image,image+0x4c0178));
    require(!saomd::ownedQuestChapterCaller(image,image-1));
    require(saomd::ownedWalletDisplayCaller(image,image+0x7b980));
    require(saomd::ownedWalletDisplayCaller(image,image+0x72a1b4));
    require(!saomd::ownedWalletDisplayCaller(image,image+0x3fbe50));
    require(!saomd::ownedWalletDisplayCaller(image,image+0x10c908));
    require(!saomd::ownedWalletDisplayCaller(image,image-1));
    for(auto at:{0x708a6cu,0x708b88u,0x708f70u,0x709080u})require(saomd::ownedMenuOnlineCaller(image,image+at));
    for(auto at:{0x3fbe54u,0x6b9a28u,0x32ac24u,0x721a28u,0x7b980u})require(!saomd::ownedMenuOnlineCaller(image,image+at));
    for(unsigned flags=0;flags<8;++flags)require(saomd::privateCoopLobby(flags&1,flags&2,flags&4)==(bool(flags&4)&&(bool(flags&1)||!(flags&2))));
  }
  std::printf("PASS: %u private Photon route, mapped ID, clean auth and SDK-object lifetime assertions; no network.\n",checks);
}
