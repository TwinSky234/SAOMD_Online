#include "../native/PhotonRoute.hpp"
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
static void *setUser(void *p,const void *s){auto *target=static_cast<unsigned char *>(p)+72;destroy(target);construct(target,static_cast<const String *>(s)->text);return p;}
static std::u32string text(void *p){return static_cast<String *>(p)->text;}
int main(){saomd::PhotonFunctions f{construct,destroy,constructAuth,destroyAuth,setUser};
  for(auto id:{0u,1u,99999999u,2147483648u}){bool stopped=false;try{saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Town,id);}catch(const std::invalid_argument&){stopped=true;}
    require(stopped&&strings==0&&auths==0);}
  {
    saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Town,123456789);
    auto ctor=route.constructorArguments();require(text(ctor.appId)==U"9b037705-051b-4962-bb0a-0b18097520db");
    require(text(ctor.appVersion)==U"saomd-p44869-private-town-dev-v4");
    auto connect=route.connectArguments();require(connect.serverType==0&&text(connect.nameServer)==U"ns.photonengine.io:5058");
    require(text(connect.nickname)==U"123456789"&&text(route.region())==U"asia");
    auto *auth=static_cast<unsigned char *>(connect.authentication);require(auth[8]==255);
    require(text(auth+16).empty()&&text(auth+96).empty());require(text(auth+72)==U"123456789");
    require(static_cast<String *>(connect.nickname)->text!=reinterpret_cast<String *>(auth+72)->text);
    require(strings==8&&auths==1);
  }
  require(strings==0&&auths==0);
  {saomd::PhotonRoute route(f,saomd::PhotonRoute::Kind::Party,2147483647);
    require(text(route.constructorArguments().appVersion)==U"saomd-p44869-private-dev-v1");require(text(route.connectArguments().nickname)==U"2147483647");}
  require(strings==0&&auths==0);
  std::printf("PASS: %u private Photon route, mapped ID, clean auth and SDK-object lifetime assertions; no network.\n",checks);
}
