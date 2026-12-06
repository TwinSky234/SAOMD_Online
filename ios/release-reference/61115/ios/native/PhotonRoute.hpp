#pragma once
#include <cstdint>
#include <string>
#include <stdexcept>
namespace saomd {
// Original SDK objects, NOT std::string or Android/JNI objects. The separate
// ARM64 fixture verifies construction, ID copy and destruction against build609.
struct PhotonFunctions {
  void *(*stringFromWide)(void *,const char32_t *);
  void (*destroyString)(void *);
  void *(*constructAuth)(void *);
  void (*destroyAuth)(void *);
  void *(*setUserId)(void *,const void *);
  bool valid()const{return stringFromWide&&destroyString&&constructAuth&&destroyAuth&&setUserId;}
};
class PhotonString final {
  PhotonFunctions functions_;alignas(8) unsigned char bytes_[24]{};
public:
  PhotonString(PhotonFunctions functions,const std::string &ascii):functions_(functions){
    if(!functions.valid()||ascii.size()>128||ascii.find('\0')!=std::string::npos)throw std::invalid_argument("Invalid Photon string input");
    std::u32string wide;for(unsigned char c:ascii){if(c>127)throw std::invalid_argument("Unexpected Photon route character");wide.push_back(c);}
    functions_.stringFromWide(bytes_,wide.c_str());
  }
  ~PhotonString(){functions_.destroyString(bytes_);}
  PhotonString(const PhotonString &)=delete;PhotonString &operator=(const PhotonString &)=delete;
  void *get(){return bytes_;}
};
class PhotonAuth final {
  // Build609 userId is +0x60 via7a0a98. Setter7a0a68 writes the +0x48
  // token/secret and makes opAuthenticate emit TOKEN-only, not USER_ID.
  PhotonFunctions functions_;alignas(8) unsigned char bytes_[120]{};
public:
  PhotonAuth(PhotonFunctions functions,PhotonString &user):functions_(functions){
    if(!functions.valid())throw std::invalid_argument("Missing original Photon functions");
    functions_.constructAuth(bytes_);
    try{functions_.setUserId(bytes_,user.get());}catch(...){functions_.destroyAuth(bytes_);throw;}
  }
  ~PhotonAuth(){functions_.destroyAuth(bytes_);}
  PhotonAuth(const PhotonAuth &)=delete;PhotonAuth &operator=(const PhotonAuth &)=delete;
  void *get(){return bytes_;}
};
inline const char *privatePhotonApp(){return "9b037705-051b-4962-bb0a-0b18097520db";}
inline const char *privatePhotonVersion(bool town){return town?"saomd-p44869-private-town-dev-v4":"saomd-p44869-private-dev-v1";}
class PhotonConstructorConfiguration final {
 PhotonString app_,version_;
public:
 PhotonConstructorConfiguration(PhotonFunctions f,bool town):app_(f,privatePhotonApp()),version_(f,privatePhotonVersion(town)){}
 void *app(){return app_.get();}void *version(){return version_.get();}
};
class PhotonRoute final {
public:enum class Kind {Town,Party};
  struct ConstructorArguments {void *appId,*appVersion;};
  struct ConnectArguments {void *authentication,*nickname,*nameServer;std::uint8_t serverType;};
private:
  static std::string userID(std::uint32_t id){if(id<100000000||id>INT32_MAX)throw std::invalid_argument("Registered multiplayer identity unavailable");return std::to_string(id);}
  // Validate the identity first, before constructing any original SDK object.
  std::string id_;PhotonString app_,version_,server_,region_,user_;PhotonAuth auth_;
public:
  PhotonRoute(PhotonFunctions f,Kind kind,std::uint32_t nativeID):id_(userID(nativeID)),
    app_(f,privatePhotonApp()),
    version_(f,privatePhotonVersion(kind==Kind::Town)),
    server_(f,"ns.photonengine.io:5058"),region_(f,"asia"),user_(f,id_),auth_(f,user_){}
  ConstructorArguments constructorArguments(){return {app_.get(),version_.get()};}
  ConnectArguments connectArguments(){return {auth_.get(),user_.get(),server_.get(),0};}
  void *region(){return region_.get();}
  // These are arguments for original calls, not invented callbacks or a
  // connection result. The original SDK still owns all network/room state.
};
}
