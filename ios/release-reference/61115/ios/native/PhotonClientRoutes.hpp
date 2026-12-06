#pragma once
#include "PhotonRoute.hpp"
#include "PhotonPreparedClients.hpp"
#include <memory>
#include <unordered_map>
namespace saomd {
// Owns SDK argument storage for EACH original client until its destructor has
// returned. This does not open sockets, bypass offline mode or invent callbacks.
class PhotonClientRoutes final {
public:
  enum class Decision {PassThrough=0,Rewrite=1,Block=-1};
  enum class Phase {Constructing,Constructed,Connecting,Connected,Disconnected,Failed,Destroying};
  struct Token {void *client=nullptr;std::uint64_t generation=0;};
private:
  struct Entry {std::unique_ptr<PhotonRoute> route;std::uint64_t generation;Phase phase=Phase::Constructing;
    std::uint32_t wire=0;const void *nativeApi=nullptr;std::uint64_t local=0;};
  PhotonFunctions functions_;std::uintptr_t image_;std::uint64_t generation_=0;
  std::unordered_map<void *,Entry> clients_;
  Entry *find(Token token){auto at=clients_.find(token.client);return at!=clients_.end()&&at->second.generation==token.generation?&at->second:nullptr;}
public:
  PhotonClientRoutes(PhotonFunctions f,std::uintptr_t image):functions_(f),image_(image){if(!f.valid()||!image)throw std::invalid_argument("Original SDK unavailable");}
  bool isCommonDestructor(std::uintptr_t function)const{return function==image_+0x790a34;}
  Token bind(void *client,void *listener,std::uintptr_t returnAddress,PhotonRoute::Kind kind,std::uint32_t id,
      bool nativeWireIdentityVerified,bool nativeDriverVerified){
    // These proof gates stay false in the observation-only bridge. A valid
    // backend numeric ID alone cannot prove native packet identity is wired.
    if(!nativeWireIdentityVerified||!nativeDriverVerified||!client||!listener||
       reinterpret_cast<std::uintptr_t>(listener)>UINTPTR_MAX-8||
       reinterpret_cast<std::uintptr_t>(client)!=reinterpret_cast<std::uintptr_t>(listener)+8||
       returnAddress!=image_+0x10c798||clients_.count(client)||generation_==UINT64_MAX)
      throw std::invalid_argument("Photon client activation context unavailable");
    auto route=std::make_unique<PhotonRoute>(functions_,kind,id);auto generation=++generation_;
    clients_.emplace(client,Entry{std::move(route),generation,Phase::Constructing,id});return {client,generation};
  }
  Token adoptPrepared(const PhotonPreparedClients::Entry &observation,std::uint32_t id,const void *api,std::uint64_t local,bool ownerVerified,bool nativeIdle){
    if(!ownerVerified||!nativeIdle||!api||local!=id||observation.image!=image_||!observation.generation||
       !observation.configured||!observation.returned||observation.destroying||!observation.client||!observation.listener||
       reinterpret_cast<std::uintptr_t>(observation.client)!=reinterpret_cast<std::uintptr_t>(observation.listener)+8||
       clients_.count(observation.client)||generation_==UINT64_MAX)throw std::invalid_argument("Unproven prepared SDK client");
    auto route=std::make_unique<PhotonRoute>(functions_,observation.town?PhotonRoute::Kind::Town:PhotonRoute::Kind::Party,id);
    auto generation=++generation_;clients_.emplace(observation.client,Entry{std::move(route),generation,Phase::Constructed,id,api,local});return {observation.client,generation};
  }
  bool bindNativeIdentity(Token token,const void *api,std::uint64_t local){
    auto *entry=find(token);if(!entry||entry->phase!=Phase::Constructing||!api||entry->nativeApi)return false;
    entry->nativeApi=api;entry->local=local;return true;
  }
  bool ownsNativeIdentity(Token token,const void *api,std::uint64_t local,std::uint32_t wire){
    auto *entry=find(token);return entry&&entry->phase==Phase::Connected&&entry->nativeApi&&entry->nativeApi==api&&entry->local==local&&entry->wire==wire;
  }
  Decision constructor(Token token,std::uintptr_t returnAddress,void *&app,void *&version){
    auto *entry=find(token);if(!entry||returnAddress!=image_+0x10c798)return Decision::PassThrough;
    if(entry->phase!=Phase::Constructing)return Decision::Block;
    auto args=entry->route->constructorArguments();app=args.appId;version=args.appVersion;return Decision::Rewrite;
  }
  bool constructorReturned(Token token){auto *entry=find(token);if(!entry||entry->phase!=Phase::Constructing)return false;entry->phase=Phase::Constructed;return true;}
  Decision connect(void *client,std::uintptr_t returnAddress,PhotonRoute::ConnectArguments &args){
    auto at=clients_.find(client);
    if(at==clients_.end()||(returnAddress!=image_+0x10ca38&&returnAddress!=image_+0x10caf4))return Decision::PassThrough;
    auto &entry=at->second;if(entry.phase!=Phase::Constructed&&entry.phase!=Phase::Disconnected&&entry.phase!=Phase::Failed)return Decision::Block;
    args=entry.route->connectArguments();entry.phase=Phase::Connecting;return Decision::Rewrite;
  }
  // Observed actual SDK return only. Accepted means a connection was queued;
  // the original listener still decides whether it connected successfully.
  bool connectReturned(Token token,bool accepted){auto *entry=find(token);if(!entry||entry->phase!=Phase::Connecting)return false;if(!accepted)entry->phase=Phase::Failed;return true;}
  bool observedConnectReturn(Token token,std::int32_t error){auto *entry=find(token);if(!entry||entry->phase!=Phase::Connecting)return false;
    entry->phase=error==0?Phase::Connected:Phase::Failed;return true;}
  bool observedDisconnectReturn(Token token){auto *entry=find(token);if(!entry||entry->phase==Phase::Constructing||entry->phase==Phase::Destroying)return false;entry->phase=Phase::Disconnected;return true;}
  Decision region(void *client,std::uintptr_t returnAddress,void *&region){
    auto at=clients_.find(client);if(at==clients_.end()||returnAddress!=image_+0x10ce04)return Decision::PassThrough;
    if(at->second.phase==Phase::Constructing||at->second.phase==Phase::Destroying)return Decision::Block;
    region=at->second.route->region();return Decision::Rewrite;
  }
  // Must be called AFTER the real SDK client's destructor, never merely after
  // a leave-room request or a directory response. Old generations cannot retire
  // a newly created client that reuses the same address.
  Token originalDestructorEntered(void *client){
    auto at=clients_.find(client);if(at==clients_.end()||at->second.phase==Phase::Destroying)return {};
    at->second.phase=Phase::Destroying;return {client,at->second.generation};
  }
  bool originalDestructorReturned(Token token){auto *entry=find(token);if(!entry||entry->phase!=Phase::Destroying)return false;clients_.erase(token.client);return true;}
  Phase phase(Token token){auto *entry=find(token);if(!entry)throw std::invalid_argument("Stale Photon client");return entry->phase;}
  // Installation failed before any native call could enter these routes.
  bool discardUnactivated(){for(const auto &row:clients_)if(row.second.phase!=Phase::Constructed)return false;clients_.clear();return true;}
  bool empty()const{return clients_.empty();}
};
}
