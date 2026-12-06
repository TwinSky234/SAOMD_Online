#include "PhotonRuntime.h"
#include "PvpRuntime.h"
#include "PhotonPrelude.hpp"
#include "PhotonDiagnosticText.hpp"
#include "PhotonTownSnapshot.hpp"
#include "CoopRoomName.hpp"
#include "NativeUserInfo.hpp"
#include "OwnedWalletDisplay.hpp"
#include "NativeAppDefaults.hpp"
#include "PhotonClientRouteService.hpp"
#include "ScoutRoster.hpp"
#include "PhotonOwnership.hpp"
#include "PhotonPeerTeam.hpp"
#include "PhotonPeerRequest.hpp"
#include "CoopPeerProfileDelivery.hpp"
#include "NativeJSON.hpp"
#include "CoopDeparture.hpp"
#include "CoopUpdateDelivery.hpp"
#include "PhotonMessageService.hpp"
#include "CoopReturn.hpp"
#include "NativeFormationData.hpp"
#include "CoopPartyService.hpp"
#include "CoopJoinService.hpp"
#include "CoopJoinDelivery.hpp"
#include "CoopSearchService.hpp"
#include "CoopControllerSession.hpp"
#include "GameplayRuntime.h"
#include "QuestRankRuntime.h"
#import "../backend/SAOCoopContract.h"
#include "frida-gum.h"
#include <array>
#include <atomic>
#include <cstdlib>
#include <unordered_map>
#include <unordered_set>
#include <vector>
#include <stdexcept>

namespace {
struct Runtime;
Runtime *installed=nullptr;
struct InstallDiagnostic {
 std::string stage="not-attempted",reason;std::uintptr_t offset=0,image=0;
 int result=0;unsigned attempts=0,replacements=0,listeners=0;bool alreadyInstalled=false;
} installDiagnostic;
enum class Listen {BaseConstructor,ConnectReturn,DisconnectReturn,Destructor,IncomingMessage,MessageDestructor,Frame,CreateRoomName};
struct Tag {Runtime *runtime;Listen kind;};
struct Invocation {void *object;std::uint64_t generation;bool entered;};
using Constructor=void *(*)(void *,void *,const void *,const void *,std::uint8_t,std::uint8_t,std::uint8_t);
using Connect=bool (*)(void *,const void *,const void *,const void *,std::uint8_t);
using Region=bool (*)(void *,const void *);
using Properties=void (*)(void *,const void *);
using Publish=bool (*)(void *,const void *,bool);
using Actor=std::uint64_t (*)(void *,std::int32_t);
using Offline=bool(*)(const void *);
using Ready=void(*)(void *,bool);
using Send=bool(*)(void *,std::uint8_t,const void *,std::int16_t,bool,const void *);
using CreateReply=std::function<void(void *,bool,std::int32_t)>;
using CreateDriver=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,CreateReply);
using JoinReply=std::function<void(std::string *,std::int32_t,std::uint32_t,saomd::CoopDifficulty,bool,std::int32_t)>;
using JoinDriver=void(*)(void *,const std::string &,const std::string &,std::uint64_t,const saomd::NativeValueMap &,JoinReply);
constexpr const char *playerNameKey="saomd_player_name_v1";
bool validPhotonName(const char32_t *characters,std::size_t count){
  if(!characters||!count||count>128)return false;
  for(std::size_t i=0;i<count;++i){auto c=characters[i];
    if(c<32||(c>=127&&c<=159)||(c>=0xd800&&c<=0xdfff)||c>0x10ffff)return false;
  }
  return true;
}
struct Runtime {
  struct Parent {void *network;bool town;};
  GumInterceptor *gum;std::uintptr_t image;void *routes=nullptr,*messages=nullptr;
  SAOBackendClient *__strong client;SAOStartupLedger *__strong ledger;
  NSDictionary *__strong owner;NSDictionary *__strong identity;NSString *__strong enrollment;
  BOOL(^__strong proof)(void);const void *api;std::uint64_t local;
  saomd::PhotonPreparedClients waiting;
  std::unique_ptr<saomd::PhotonConstructorConfiguration> townConfig,partyConfig;
  std::vector<Parent> parents;std::unordered_map<void *,std::uint64_t> clients;
  std::unordered_map<std::uint32_t,std::uint32_t> ownedIDs;
  std::unordered_set<void *> denied;
  std::unordered_map<void *,const void *> departureAcknowledged;
  std::unordered_map<void *,std::uint64_t> pendingCastleDepartures;
  std::unordered_map<void *,std::uint64_t> castleReadyRequests;
  std::unordered_set<void *> endedClients;
  std::unordered_set<void *> connectionsSeen;
  saomd::CoopControllerSession controller;CreateDriver originalCreate=nullptr;JoinDriver originalJoin=nullptr;
  struct CastleDraft {
    std::uint32_t quest=0,previousOverride=0,previousEvent=0;
    void *party=nullptr;
    bool hadParty=false,locked=false;
    std::array<std::uint32_t,6> saved{};
  } castleDraft;
  const void *emptyFloorParty=nullptr;
  unsigned guildInviteRosterRequests=0,castleLocalProfiles=0;
  saomd::CoopSearchDriver originalSearch=nullptr;std::uint64_t searchGeneration=0;unsigned searches=0;
  unsigned pendingHTTP=0,createdRooms=0,joinedRooms=0,closedRooms=0,cleanupFailures=0;
  bool heartbeatPending=false;CFAbsoluteTime heartbeatAt=0;unsigned heartbeats=0;
  std::array<GumInvocationListener *,8> listeners{};std::array<Tag,8> tags{};
  std::vector<std::uintptr_t> replacements;std::atomic<unsigned> depth{0};unsigned connected=0,rejected=0,sdkConnectCalls=0,preparedAdoptions=0,preparedDeferred=0,walletReads=0,lobbyConnects=0,deniedConnects=0,notReadyConnects=0,untrackedConnects=0;
  std::string readinessFailure,createFailure,createReason;unsigned createAttempts=0,createFields=0;std::uintptr_t createCaller=0;
  NSDictionary *__strong createFieldMetadata=nil;
  unsigned acceptedConnects=0,refusedConnects=0,connectionReturns=0,connectionFailures=0,disconnectReturns=0,regionAttempts=0,regionAccepted=0;
  std::int32_t lastConnectError=0;std::string lastConnectMessage;std::array<unsigned,32> observedSDKStates{};
  struct TownPeer {void *client;std::uint64_t generation;saomd::PhotonTownSnapshot value;};
  std::unordered_map<std::uint64_t,TownPeer> townPeers;
  unsigned departureAttempts=0,hostReplayRecoveries=0;std::string departureFailure;
  unsigned routedRoomNames=0,roomNameRejected=0;
  unsigned townPublished=0,townReceived=0,townProfiles=0,townMetadataRejected=0;std::string connectFailure;
  bool active=false;unsigned peerTeamsPublished=0,peerProfilesLoaded=0,ownedRosterRefreshes=0;
  unsigned peerOfflineFallbacks=0,readyResets=0,readyChanges=0,playerNamePublicationFailures=0;std::string peerProfileFailure;
  NSArray *__strong lastPeerRequest=nil,*__strong lastPeerDelivery=nil;
  unsigned pendingPartyProfiles=0,partyProfileRetries=0,partyProfileTimeouts=0;
  std::uintptr_t lastPeerOfflineCaller=0,lastPartyProfileCaller=0;
  unsigned partyProfilesBeforeSlots=0;
  unsigned completedPvpPeerProfiles=0,pvpPeerProfileUnavailable=0;
  std::uintptr_t lastPvpPeerCaller=0;
  Constructor originalConstructor=nullptr;Connect originalConnect=nullptr;Region originalRegion=nullptr;
  Properties originalProperties=nullptr;Publish originalPublish=nullptr;Actor originalActor=nullptr;
  saomd::CoopPeerFetch originalPeerProfiles=nullptr;
  Offline originalOffline=nullptr;unsigned tutorialClearReads=0;
  Ready originalReady=nullptr;
  saomd::CoopUpdateDriver originalUpdate=nullptr;
  Send originalSend=nullptr;unsigned outgoingPackets=0,incomingPackets=0,frames=0,reconnectObservations=0;
  unsigned battleLoadSent=0,battleLoadReceived=0,battleLoadFromPeer=0,battleLoadBlocked=0,battleLoadSDKRefused=0;
  unsigned battleSendRejected=0,battleReceiveRejected=0;
  unsigned lastBattleSendRejection=0,lastBattleReceiveRejection=0;
  Runtime(GumInterceptor *g,std::uintptr_t b,SAOBackendClient *c,SAOStartupLedger *l,NSDictionary *id,
      NSDictionary *profile,NSArray *mapping,BOOL(^p)(void)):
    gum(g),image(b),waiting(b),client(c),ledger(l),identity([id copy]),proof([p copy]){
    installDiagnostic.stage="verify-native-owner";owner=[[client existingPublicOwner:nil]copy];
    if(!SAOValidMultiplayerIdentity(identity,owner)||!proof())throw std::invalid_argument("Photon owner not ready");
    NSDictionary *state=[ledger snapshotForOwner:owner[@"player_id"]];enrollment=[state[@"enrollment"]copy];
    if(!enrollment||![state[@"original_registration"][@"player_id"]isEqual:owner[@"player_id"]])
      throw std::invalid_argument("Photon fresh enrollment unavailable");
    api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();if(!api)throw std::invalid_argument("Native API unavailable");
    local=saomd::scoutRead<std::uint64_t>(api,0x80);
    if(local!=SAOMultiplayerWireUserID(identity,owner))
      throw std::invalid_argument("Fresh native profile/wire identity not hydrated");
    // A matching numeric UID alone cannot turn the offline unlocked roster into
    // backend ownership. Require the authenticated full roster and durable ID
    // mapping to match every actual native character before installing hooks.
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    if(!SAOPhotonOwnedRoster(profile,mapping,owner,local,SAOMultiplayerWireUserID(identity,owner),roster)||!sao_read_original_formation_witness(image))
      throw std::invalid_argument("Native owned roster/formation incomplete");
    for(const auto &character:roster){
      ownedIDs.emplace(character.master,character.id);
    }
    installDiagnostic.stage="prepare-sdk-routes";routes=sao_create_private_photon_clients(image);if(!routes)throw std::invalid_argument("SDK functions unavailable");
    installDiagnostic.stage="prepare-message-scopes";messages=sao_create_photon_message_scopes();if(!messages){sao_release_private_photon_clients(routes);routes=nullptr;throw std::invalid_argument("Message lifetime scopes unavailable");}
    g_object_ref(gum);
  }
  ~Runtime(){if(messages)sao_release_photon_message_scopes(messages);if(routes)sao_release_private_photon_clients(routes);g_object_unref(gum);}
  bool ready(){
    try{
    readinessFailure="owner-context";if(!NSThread.isMainThread||!active||!proof()||![[client existingPublicOwner:nil]isEqual:owner])return false;
    readinessFailure="enrollment-or-native-identity";NSDictionary *s=[ledger snapshotForOwner:owner[@"player_id"]];
    if(![s[@"enrollment"]isEqual:enrollment]||![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:s[@"phase"]]||
      reinterpret_cast<void *(*)()>(image+0x3fbe0c)()!=api||saomd::scoutRead<std::uint64_t>(api,0x80)!=local)return false;
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    readinessFailure="owned-roster-size";if(roster.size()!=ownedIDs.size())return false;
    readinessFailure="owned-roster-record";for(const auto &row:roster){auto at=ownedIDs.find(row.master);if(row.owner!=local||at==ownedIDs.end()||at->second!=row.id)return false;}
    readinessFailure="formation-witness";if(!sao_read_original_formation_witness(image))return false;readinessFailure.clear();return true;
    }catch(...){readinessFailure="native-witness-exception";return false;}
  }
  void *localPhotonPlayer(void *sdk)const{
    auto player=reinterpret_cast<void *(*)(void *)>(image+0x7905c4)(sdk);
    return player&&saomd::scoutRead<void *>(player,0x80)==sdk?player:nullptr;
  }
  saomd::PhotonRoomFunctions playerProperties()const{
    return {reinterpret_cast<saomd::PhotonRoomKey(*)(const char *)>(image+0x7766f8),reinterpret_cast<void (*)(void *)>(image+0x773ccc),
      reinterpret_cast<void *(*)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool)>(image+0x7738a0),
      reinterpret_cast<void (*)(void *)>(image+0x773a40),reinterpret_cast<void (*)(void *,const void *,const void *)>(image+0x773214),
      reinterpret_cast<const void *(*)(const void *,const char *const *)>(image+0x385608),
      reinterpret_cast<const std::uint64_t *(*)(const void *)>(image+0x10d630)};
  }
  std::string peerName(const void *table)const{
    auto key=playerNameKey;auto field=playerProperties().find(table,&key);if(!field)return {};
    auto f=packetFunctions();if(f.type(field)!=0x73||f.dimensions(field))return {};
    auto string=reinterpret_cast<const void *(*)(const void *)>(image+0x773fb4)(field);if(!string)return {};
    auto data=saomd::scoutRead<const char32_t *>(string,8);
    auto capacity=saomd::scoutRead<std::uint32_t>(string,16),length=saomd::scoutRead<std::uint32_t>(string,20);
    if(length>capacity||!validPhotonName(data,length))return {};
    NSString *name=[[NSString alloc]initWithBytes:data length:length*sizeof(char32_t) encoding:NSUTF32LittleEndianStringEncoding];
    NSData *utf8=[name dataUsingEncoding:NSUTF8StringEncoding];
    if(!utf8.length||utf8.length>128)return {};
    return std::string(static_cast<const char *>(utf8.bytes),utf8.length);
  }
  bool publishPlayerName(void *sdk){
    try{
      auto player=localPhotonPlayer(sdk);auto user=saomd::scoutRead<const unsigned char *>(api,0x60);
      if(!player||!user||saomd::scoutRead<std::uint64_t>(user,0)!=local)return false;
      auto name=saomd::readNativeDarwinString(user+8);
      if(name.empty()||name.size()>128)return false;
      NSString *text=[[NSString alloc]initWithBytes:name.data() length:name.size() encoding:NSUTF8StringEncoding];
      NSData *utf32=[text dataUsingEncoding:NSUTF32LittleEndianStringEncoding];
      if(!utf32.length||utf32.length%sizeof(char32_t)||utf32.length>128*sizeof(char32_t))return false;
      std::u32string wide(utf32.length/sizeof(char32_t),U'\0');
      std::memcpy(wide.data(),utf32.bytes,utf32.length);
      if(!validPhotonName(wide.data(),wide.size()))return false;
      saomd::PhotonFunctions strings{};if(!sao_private_photon_functions(image,&strings))return false;
      const auto f=playerProperties();
      struct Table {alignas(8) unsigned char bytes[72]{};void (*destroy)(void *);~Table(){destroy(bytes);}} update{{},reinterpret_cast<void (*)(void *)>(image+0x772ee0)};
      reinterpret_cast<void *(*)(void *)>(image+0x772e78)(update.bytes);
      struct String {alignas(8) unsigned char bytes[24]{};void (*destroy)(void *);~String(){destroy(bytes);}} nickname{{},strings.destroyString};
      strings.stringFromWide(nickname.bytes,wide.c_str());
      struct Object {saomd::PhotonRoomKey value;void (*destroy)(void *);~Object(){destroy(value.bytes);}};
      Object key{f.key(playerNameKey),f.destroyKey};
      Object value{reinterpret_cast<saomd::PhotonRoomKey (*)(const void *)>(image+0x1b95d8)(nickname.bytes),f.destroyKey};
      f.put(update.bytes,key.value.bytes,value.value.bytes);
      if(peerName(update.bytes)!=name)return false;
      reinterpret_cast<void (*)(void *,const void *)>(image+0x79a8e0)(player,update.bytes);
      return peerName(reinterpret_cast<const void *(*)(const void *)>(image+0x79fa38)(player))==name;
    }catch(...){return false;}
  }
  void *floorParty() const{
    return reinterpret_cast<void *(*)(const void *,std::uint32_t)>(image+0x403cf4)(api,100);
  }
  unsigned char *questState() const{
    return reinterpret_cast<unsigned char *(*)()>(image+0x10b3c)();
  }
  std::uint32_t protectedID(const void *field) const{
    return reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c)(field);
  }
  void setProtectedID(void *field,std::uint32_t id) const{
    reinterpret_cast<void (*)(void *,std::uint32_t)>(image+0xb9a0)(field,id);
  }
  bool prepareCastleDraft(std::uint32_t quest){
    const auto event=saomd::conditionFreeCoopEvent(quest);
    if(event!=450101&&event!=450201)return true;
    if(!ready()||!controller.active()||!controller.pending()||castleDraft.party)return false;
    auto state=questState();
    const auto characters=sao_guild_castle_locked_characters(event);
    if(!state||![characters isKindOfClass:NSArray.class]||characters.count>3)return false;
    auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),
                                      reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    saomd::NativeFormationRow team{100,{},{}};
    for(NSUInteger i=0;i<characters.count;++i)team.characters[i]=characters[i].unsignedIntValue;
    saomd::photonTeamForFormation(local,team,roster,true);
    CastleDraft next;
    next.hadParty=floorParty()!=nullptr;
    next.party=reinterpret_cast<void *(*)(const void *)>(image+0x403d58)(api);
    if(!next.party||saomd::scoutRead<std::uint32_t>(next.party,0)!=100)return false;
    const auto owner=saomd::scoutRead<std::uint64_t>(next.party,8);
    if(owner&&owner!=local)return false;
    next.quest=quest;
    next.locked=characters.count!=0;
    next.previousOverride=protectedID(state+0x240);
    next.previousEvent=protectedID(state+0x88);
    auto slots=static_cast<unsigned char *>(next.party)+0x10;
    std::memcpy(next.saved.data(),slots,sizeof(next.saved));
    if(!next.hadParty)emptyFloorParty=next.party;
    if(emptyFloorParty==next.party&&std::all_of(next.saved.begin(),next.saved.end(),[](auto id){return id==0;}))
      next.hadParty=false;
    castleDraft=next;
    std::memcpy(slots,team.characters.data(),sizeof(team.characters));
    std::memset(slots+sizeof(team.characters),0,sizeof(team.assists));
    setProtectedID(state+0x88,event);
    setProtectedID(state+0x240,100);
    sao_project_guild_castle_selection();
    return true;
  }
  void restoreCastleDraft(){
    if(!castleDraft.party)return;
    if(reinterpret_cast<void *(*)()>(image+0x3fbe0c)()==api&&
       saomd::scoutRead<std::uint64_t>(api,0x80)==local&&floorParty()==castleDraft.party){
      std::memcpy(static_cast<unsigned char *>(castleDraft.party)+0x10,
                  castleDraft.saved.data(),sizeof(castleDraft.saved));
      if(auto state=questState()){
        const auto event=saomd::conditionFreeCoopEvent(castleDraft.quest);
        if(protectedID(state+0x240)==100)setProtectedID(state+0x240,castleDraft.previousOverride);
        if(protectedID(state+0x88)==event&&castleDraft.previousEvent!=event)
          setProtectedID(state+0x88,castleDraft.previousEvent);
      }
    }
    castleDraft={};
  }
  saomd::NativeFormationRow castleFormation() const{
    if(!castleDraft.party||floorParty()!=castleDraft.party)
      throw std::invalid_argument("Castle formation unavailable");
    saomd::NativeFormationRow row{100,{},{}};
    const auto slots=static_cast<const unsigned char *>(castleDraft.party)+0x10;
    std::memcpy(row.characters.data(),slots,sizeof(row.characters));
    std::memcpy(row.assists.data(),slots+sizeof(row.characters),sizeof(row.assists));
    return row;
  }
  saomd::PhotonPeerTeam localCastleTeam() const{
    auto user=saomd::scoutRead<const unsigned char *>(api,0x60);
    if(!controller.active()||!user||saomd::scoutRead<std::uint64_t>(user,0)!=local)
      throw std::invalid_argument("Castle player unavailable");
    const auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),
      reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
    auto team=saomd::photonTeamForFormation(local,castleFormation(),roster,true);
    team.name=saomd::readNativeDarwinString(user+8);
    return team;
  }
  bool publishSelectedTeam(void *sdk){
    // Original10c8e4 writes the account UID into this local player's properties
    // before invoking SDK connect. Add the same ten v1 fields Android reads.
    // Town clients keep their existing profile path. No formation is selected
    // or edited here, and no remote peer is inserted into the owned roster.
    auto network=static_cast<unsigned char *>(sdk)-8;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1193bf8)return true;
    try{
      auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
      const bool castle=castleDraft.party&&controller.active();
      const auto team=castle?saomd::photonTeamForFormation(local,castleFormation(),roster,true):
        saomd::selectedPhotonTeam(saomd::readNativeFormations(api,roster),roster);
      auto player=localPhotonPlayer(sdk);
      if(!player)return false;
      auto source=reinterpret_cast<const void *(*)(const void *)>(image+0x79fa38)(player);
      auto functions=playerProperties();
      saomd::PhotonPeerProperties properties(reinterpret_cast<void *(*)(void *)>(image+0x772e78),
        reinterpret_cast<void (*)(void *)>(image+0x772ee0),functions,team,castle);
      if(!properties.valid()||!ready())return false;
      reinterpret_cast<void (*)(void *,const void *)>(image+0x79a8e0)(player,properties.data());
      saomd::PhotonPeerTeam stored;
      if(!saomd::readPhotonPeerTeam(functions,source,local,stored,castle))return false;
      for(unsigned i=0;i<3;++i){auto a=team.characters[i],b=stored.characters[i];if(a.id!=b.id||a.master!=b.master||a.level!=b.level)return false;}
      ++peerTeamsPublished;return true;
    }catch(...){return false;}
  }
  bool adoptWaiting(void *sdk){
    if(!ready())return false;
    for(const auto &observation:waiting.live())if(observation.client==sdk){
      auto network=static_cast<unsigned char *>(observation.listener);
      bool idle=saomd::scoutRead<std::uintptr_t>(network,0)==image+(observation.town?0x1099788:0x1193bf8)&&
        saomd::preparedPhotonIdle(saomd::scoutRead<std::uint8_t>(network,0x298),saomd::scoutRead<std::uint32_t>(sdk,0x1b0),reinterpret_cast<const std::string *>(network+0x2a0)->empty());
      auto n=sao_adopt_prepared_photon_client(routes,&observation,identity,owner,api,local,true,idle);
      if(!n)return false;clients.emplace(sdk,n);denied.erase(sdk);++preparedAdoptions;
      auto retiring=waiting.destroying(sdk);waiting.destroyed(sdk,retiring);return true;
    }
    return false;
  }
  saomd::PhotonPacketFunctions packetFunctions()const{
    return {reinterpret_cast<void *(*)(void *,const void *,std::uint8_t,std::uint8_t,unsigned,const int *,bool)>(image+0x7738a0),
      reinterpret_cast<void(*)(void *)>(image+0x773a40),reinterpret_cast<void(*)(void *,const void *,const void *)>(image+0x773214),
      reinterpret_cast<const void *(*)(const void *,const std::uint8_t *)>(image+0x1b1844),reinterpret_cast<unsigned(*)(const void *)>(image+0x7739e4),
      reinterpret_cast<unsigned(*)(const void *)>(image+0x773a04),reinterpret_cast<std::uint64_t(*)(const void *)>(image+0x1b7030)};
  }
  saomd::PhotonTownPacket townPacket()const{return {packetFunctions(),reinterpret_cast<const void *(*)(const void *)>(image+0x773fb4)};}
  unsigned packetType(const void *packet)const{
    return packet?reinterpret_cast<unsigned(*)(const void *)>(image+0x1b7028)(&packet):0;
  }
  bool publishTown(void *sdk,void *packet){
    auto network=static_cast<unsigned char *>(sdk)-8;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1099788)return true;
    try{auto serializer=townPacket();auto id=serializer.character(packet);if(!id)return true;
      auto roster=saomd::readScoutRoster(api,reinterpret_cast<saomd::ScoutMasterGetter>(image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(image+0xcc74));
      for(const auto &row:roster)if(row.id==id&&row.owner==local){
        auto user=saomd::scoutRead<const void *>(api,0x60);
        auto title=user?saomd::scoutRead<std::uint32_t>(user,0x118):0;
        if(!serializer.publish(packet,{local,row.id,row.master,row.level,0,title}))return false;++townPublished;return true;
      }
    }catch(...){}++townMetadataRejected;return false;
  }
  void observeTown(void *network,void *sdk,std::uint64_t generation,const void *packet,std::uint64_t actor){
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1099788)return;
    try{saomd::PhotonTownSnapshot value;if(!townPacket().read(packet,value))return;
      if(value.owner!=actor||!saomd::photonRoomPeerActor(network,value.owner,local))throw std::invalid_argument("Town peer actor mismatch");
      auto master=reinterpret_cast<void *(*)()>(image+0x66409c)();
      if(!master||!reinterpret_cast<void *(*)(void *,std::uint32_t)>(image+0x554c8)(master,value.master))throw std::invalid_argument("Town master absent");
      if(!townPeers.count(value.owner)&&townPeers.size()>=64)return;
      townPeers.insert_or_assign(value.owner,TownPeer{sdk,generation,value});++townReceived;
    }catch(...){++townMetadataRejected;}
  }
  void clearTown(void *sdk){for(auto at=townPeers.begin();at!=townPeers.end();)if(at->second.client==sdk)at=townPeers.erase(at);else ++at;}
  std::uint64_t token(void *c){auto at=clients.find(c);return at==clients.end()?0:at->second;}
  void retire(void *c,std::uint64_t n){if(token(c)==n){clients.erase(c);departureAcknowledged.erase(c);pendingCastleDepartures.erase(c);castleReadyRequests.erase(c);endedClients.erase(c);connectionsSeen.erase(c);}denied.erase(c);}
  NSDictionary *castleLoadout(){
    if(!controller.active()||controller.pending())return nil;
    const auto snapshot=sao_gameplay_material_refresh_witness();
    if(!snapshot)return nil;
    const auto selected=castleFormation();
    if(!selected.characters[0])return nil;
    NSMutableArray *loadout=[NSMutableArray arrayWithCapacity:3];
    for(const auto character:selected.characters){
      if(!character)continue;
      for(NSDictionary *row in snapshot[@"assignments"])if([row[@"character_id"]isEqual:@(character)]){
        [loadout addObject:row];break;
      }
    }
    if(loadout.count!=std::count_if(selected.characters.begin(),selected.characters.end(),[](auto id){return id!=0;}))return nil;
    return @{@"room_number":@(controller.room().room.c_str()),@"session_id":@(controller.room().session.c_str()),@"loadout":loadout};
  }
  void closeDirectorySession(const saomd::CoopDirectoryEnd &ended){
    if(ended.session.empty())return;
    restoreCastleDraft();
    // Retire local state even on owner drift, but never send an old room's
    // cleanup using a replacement account's credential.
    if(![[client existingPublicOwner:nil]isEqual:owner]){++cleanupFailures;return;}
    NSDictionary *request=@{@"protocol":@1,@"client_build":@555,@"action":ended.host?@"close":@"leave",
      @"session_id":@(ended.session.c_str()),@"room_number":@(ended.room.c_str())};
    // Retired synchronously, before HTTP. The next native create/join can run;
    // delayed old cleanup carries its own exact session and cannot clear it.
    ++pendingHTTP;
    [client requestCoopDirectory:request completion:^(NSDictionary *reply,NSError *error){
      if(!error&&SAOValidCoopReply(reply,request))++closedRooms;else ++cleanupFailures;--pendingHTTP;
    }];
  }
  void originalRoomEnded(const void *network,void *sdk,std::uint64_t generation){
    if(!controller.active()||controller.pending()||!controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),generation)||
       saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1193bf8||!saomd::originalCoopReturnClean(network,api,local)||!ready())return;
    closeDirectorySession(controller.originalRoomEnded(*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(network)+0x2a0),reinterpret_cast<std::uintptr_t>(sdk),generation));
  }
  void prepareHostReplay(){
    if(!controller.active()||controller.pending()||!controller.room().host||!controller.nativeLobbyBound()||!ready())return;
    for(const auto &entry:clients){auto sdk=entry.first;auto network=static_cast<unsigned char *>(sdk)-8;
      auto ack=departureAcknowledged.find(sdk);
      if(!controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),entry.second)||ack==departureAcknowledged.end()||
         !connectionsSeen.count(sdk)||saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1193bf8||
         !saomd::originalCoopHostReplayReady(network,api,local,ack->second))continue;
      const auto room=controller.room().room;
      if(saomd::readNativeDarwinString(network+0x2a0)!=room||
         saomd::readNativeDarwinString(static_cast<const unsigned char *>(ack->second)+0x50)!=room)return;
      NSDictionary *formation=[sao_read_original_formation_witness(image)copy];if(!formation)return;
      // Both are original native methods. The zero-phase setter only writes
      // the transient start phase; clearParty destroys the ended Party model.
      reinterpret_cast<void(*)(const void *)>(image+0x402528)(api);
      reinterpret_cast<void(*)(void *,std::uint8_t)>(image+0x3861a4)(network,0);
      if(![sao_read_original_formation_witness(image)isEqual:formation]||!saomd::originalCoopReturnClean(network,api,local))
        throw std::runtime_error("Host replay cleanup witness changed");
      originalRoomEnded(network,sdk,entry.second);
      if(controller.active())throw std::runtime_error("Ended host controller not retired");
      departureAcknowledged.erase(sdk);++hostReplayRecoveries;return;
    }
  }
  void directoryHeartbeat(const void *network){
    auto now=CFAbsoluteTimeGetCurrent();
    if(!controller.active()||controller.pending()||heartbeatPending||now-heartbeatAt<30||
       saomd::scoutRead<std::uintptr_t>(network,0)!=image+0x1193bf8||saomd::scoutRead<std::uint32_t>(network,8+0x1b0)!=15||!ready())return;
    const auto &room=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(network)+0x2a0);
    auto selected=controller.room();if(selected.room!=room)return;
    NSDictionary *request=@{@"protocol":@1,@"client_build":@555,@"action":@"heartbeat",@"session_id":@(selected.session.c_str()),@"room_number":@(room.c_str())};
    heartbeatPending=true;heartbeatAt=now;++pendingHTTP;
    [client requestCoopDirectory:request completion:^(NSDictionary *reply,NSError *error){
      if(!error&&SAOValidCoopReply(reply,request))++heartbeats;else ++cleanupFailures;heartbeatPending=false;--pendingHTTP;
    }];
  }
  void rollback(){
    restoreCastleDraft();
    active=false;gum_interceptor_begin_transaction(gum);
    for(auto offset:replacements)gum_interceptor_revert(gum,reinterpret_cast<void *>(image+offset));
    for(auto &listener:listeners)if(listener)gum_interceptor_detach(gum,listener);
    gum_interceptor_end_transaction(gum);
    for(auto &listener:listeners)if(listener){g_object_unref(listener);listener=nullptr;}
    replacements.clear();
  }
};
struct Depth {Runtime *r;explicit Depth(Runtime *v):r(v){++r->depth;}~Depth(){--r->depth;}};
Runtime *replacement(){
  auto context=gum_interceptor_get_current_invocation();
  return context?static_cast<Runtime *>(gum_invocation_context_get_replacement_data(context)):nullptr;
}
std::uintptr_t caller(){auto context=gum_interceptor_get_current_invocation();return context?reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(context)):0;}

void *construct(void *self,void *listener,const void *app,const void *version,std::uint8_t protocol,std::uint8_t serialization,std::uint8_t autoLobby){
  auto r=replacement();Depth depth(r);auto address=caller();
  bool scoped=NSThread.isMainThread&&!r->parents.empty()&&r->parents.back().network==listener&&
    static_cast<unsigned char *>(self)==static_cast<unsigned char *>(listener)+8&&address==r->image+0x10c798;
  std::uint64_t pending=0;
  if(scoped){
    r->denied.insert(self);
    // Prepare public deployment config even during a transient profile refresh.
    // Authentication/route admission still requires the verified live owner.
    bool configured=false;
    try{auto &config=r->parents.back().town?r->townConfig:r->partyConfig;
      if(!config){saomd::PhotonFunctions f{};if(!sao_private_photon_functions(r->image,&f))throw std::runtime_error("SDK config unavailable");config=std::make_unique<saomd::PhotonConstructorConfiguration>(f,r->parents.back().town);}
      app=config->app();version=config->version();configured=true;
    }catch(...){++r->rejected;}
    pending=r->waiting.begin(self,listener,address,r->parents.back().town,configured);
  }
  auto result=r->originalConstructor(self,listener,app,version,protocol,serialization,autoLobby);
  if(pending)r->waiting.returned(self,pending,result==self);
  return result;
}
bool connect(void *self,const void *auth,const void *nickname,const void *server,std::uint8_t type){
  auto r=replacement();Depth depth(r);if(NSThread.isMainThread)++r->sdkConnectCalls;auto generation=NSThread.isMainThread?r->token(self):0;
  if(NSThread.isMainThread&&r->denied.count(self)){r->adoptWaiting(self);generation=r->token(self);if(!generation){++r->deniedConnects;return false;}}
  if(!generation){if(NSThread.isMainThread)++r->untrackedConnects;return r->originalConnect(self,auth,nickname,server,type);}
  if(!r->ready()){r->connectFailure="owner-witness";++r->notReadyConnects;return false;}
  saomd::PhotonRoute::ConnectArguments args{};
  int decision=sao_route_photon_connect(r->routes,self,caller(),&args);
  if(decision!=1){r->connectFailure="route-phase";++r->rejected;return false;}
  auto network=static_cast<unsigned char *>(self)-8;
  bool partyNetwork=saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8;
  bool pvp=partyNetwork&&network[0x324]==2&&network[0x481];
  bool lobby=partyNetwork&&saomd::privateCoopLobby(r->controller.active(),r->controller.pending(),reinterpret_cast<const std::string *>(network+0x2a0)->empty());
  if(lobby)++r->lobbyConnects;
  bool wrongRoom=pvp?(r->controller.active()||r->controller.pending()||!sao_pvp_room_peer(network,r->local)):
    partyNetwork&&((!lobby&&(!r->controller.active()||*reinterpret_cast<const std::string *>(network+0x2a0)!=r->controller.room().room))||
     (r->controller.active()&&!r->controller.observeNativeAttempt(r->controller.generation(),reinterpret_cast<std::uintptr_t>(self),generation)));
  if(wrongRoom){
    r->connectFailure="controller-room-context";++r->rejected;sao_observe_photon_client_return(r->routes,self,generation,0,false);return false;
  }
  if(!r->publishPlayerName(self))++r->playerNamePublicationFailures;
  if(!r->publishSelectedTeam(self)){
    r->connectFailure="selected-peer-team";++r->rejected;
    // The route is already Connecting. Retire that attempted transition just
    // as for an SDK rejection, so correcting the team permits a later retry.
    sao_observe_photon_client_return(r->routes,self,generation,0,false);return false;
  }
  // The SDK can reuse its local player across rooms. Clear its original rd
  // property before any new private party can inherit the previous value.
  if(partyNetwork){r->originalReady(network,false);++r->readyResets;}
  bool accepted=r->originalConnect(self,args.authentication,args.nickname,args.nameServer,args.serverType);
  if(pvp){
    sao_pvp_observe_room(network,r->local,NO);
    if(!accepted)sao_pvp_room_disconnected(network);
  }
  r->connectFailure=accepted?"":"sdk-refused";
  if(accepted)++r->acceptedConnects;else ++r->refusedConnects;
  sao_observe_photon_client_return(r->routes,self,generation,0,accepted);return accepted;
}
bool offline(const void *master){
  auto r=replacement();Depth depth(r);
  // Original tutorial-clear getter4fdad4 returns true for EVERY guide when
  // offline, before reading tutorial_clear_state_{type}. An empty new save
  // consequently skips the name/training/scout guides. Restore only that
  // getter's original preference-reading branch for this enrolled owner;
  // native special-case types and actually saved clears remain authoritative.
  if(NSThread.isMainThread&&caller()==r->image+0x4fdaf0&&r->proof()){
    NSDictionary *state=[r->ledger snapshotForOwner:r->owner[@"player_id"]];
    if([state[@"enrollment"]isEqual:r->enrollment]&&
       [state[@"original_flow_revision"]isEqual:@1]&&
       [state[@"original_registration"][@"player_id"]isEqual:r->owner[@"player_id"]]&&
       [@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]]&&
       reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==r->api&&
       saomd::scoutRead<std::uint64_t>(r->api,0x80)==r->local){
      ++r->tutorialClearReads;return false;
    }
  }
  if(NSThread.isMainThread&&(saomd::ownedWalletDisplayCaller(r->image,caller())||saomd::ownedMenuOnlineCaller(r->image,caller())||saomd::ownedQuestChapterCaller(r->image,caller()))&&r->proof()&&
     reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()==r->api&&saomd::scoutRead<std::uint64_t>(r->api,0x80)==r->local){++r->walletReads;return false;}
  // Original BaseScene virtual5a0 receives pushShopEventName. In the offline
  // image its 229b64 branch returns before dispatching Character Scout type2.
  // Keep the original payload and native scene transition; only remove that
  // offline rejection for the already-verified owner and original handler.
  if(NSThread.isMainThread&&caller()==r->image+0x229b64&&r->proof()){
    auto ctx=gum_interceptor_get_current_invocation();auto scene=reinterpret_cast<const void *>(ctx->cpu_context->x[19]);
    auto table=scene?saomd::scoutRead<const std::uintptr_t *>(scene,0):nullptr;
    if(table&&table[0x5a0/8]==r->image+0x229b3c)return false;
  }
  // Original NetworkLogic10c8e4 otherwise returns before reaching SDK connect.
  // Only this exact callsite may use the already-verified private client. All
  // other offline reads, including other accounts/scenes, keep original behavior.
  if(NSThread.isMainThread&&caller()==r->image+0x10c908){
    auto ctx=gum_interceptor_get_current_invocation();auto cpu=ctx->cpu_context;
    auto network=reinterpret_cast<unsigned char *>(cpu->x[19]);
    if(network){if(!r->token(network+8))r->adoptWaiting(network+8);if(r->token(network+8)&&r->ready())return false;}
  }
  return r->originalOffline(master);
}
bool region(void *self,const void *name){
  auto r=replacement();Depth depth(r);
  if(!NSThread.isMainThread||!r->token(self))return r->originalRegion(self,name);
  if(!r->ready())return false;void *selected=nullptr;
  if(sao_route_photon_region(r->routes,self,caller(),&selected)!=1){++r->rejected;return false;}
  ++r->regionAttempts;bool accepted=r->originalRegion(self,selected);if(accepted)++r->regionAccepted;return accepted;
}
void setReady(void *network,bool value){
  auto r=replacement();Depth depth(r);auto sdk=static_cast<unsigned char *>(network)+8;
  if(!NSThread.isMainThread||!r->token(sdk)){r->originalReady(network,value);return;}
  if(saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1193bf8||!r->localPhotonPlayer(sdk)){++r->rejected;return;}
  if(!value&&caller()==r->image+0x388e34){r->originalReady(network,false);++r->readyResets;return;}
  if(!r->ready()||saomd::scoutRead<std::uint8_t>(network,0x298)!=5||
     !r->publishSelectedTeam(sdk)){++r->rejected;return;}
  const auto quest=saomd::scoutRead<std::uint32_t>(network,0x334);
  const auto event=saomd::conditionFreeCoopEvent(quest);
  if(event==450101||event==450201){
    const auto request=++r->castleReadyRequests[sdk];
    if(value){
      const auto token=r->token(sdk),generation=r->controller.generation();
      try{
        auto loadout=r->castleLoadout();
        if(!loadout||!r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),token)){++r->rejected;return;}
        [r->client requestSocialAction:@"guild-castle-ready" input:loadout completion:^(NSDictionary *response,NSError *error){
          const auto found=r->castleReadyRequests.find(sdk);
          if(found==r->castleReadyRequests.end()||found->second!=request||!r->ready()||
             !r->controller.matches(generation)||r->token(sdk)!=token)return;
          try{
            if(error||![response[@"ready"]isEqual:@YES]||![r->castleLoadout() isEqual:loadout]||
               saomd::scoutRead<std::uint8_t>(network,0x298)!=5){++r->rejected;return;}
            r->originalReady(network,true);++r->readyChanges;
          }catch(...){++r->rejected;}
        }];
      }catch(...){++r->rejected;}
      return;
    }
  }
  // Original38b17c publishes boolean rd; its SDK callbacks update remote slots.
  r->originalReady(network,value);
  ++r->readyChanges;
}
void properties(void *network,const void *table){
  auto r=replacement();Depth depth(r);auto client=static_cast<unsigned char *>(network)+8;
  auto generation=NSThread.isMainThread?r->token(client):0;
  if(!generation){r->originalProperties(network,table);return;}
  if(!r->ready())return;
  const void *translated=nullptr;void *handle=nullptr;unsigned slot=0;
  int result=sao_prepare_private_party_properties(r->routes,client,generation,r->identity,r->owner,table,r->image,r->image+0x38545c,
    ^BOOL{return r->ready();},&translated,&handle,&slot);
  if(result<0){++r->rejected;return;}
  try{r->originalProperties(network,translated);}catch(...){sao_release_private_party_properties(handle);throw;}
  sao_release_private_party_properties(handle);
}
bool publish(void *room,const void *table,bool forward){
  auto r=replacement();Depth depth(r);auto address=caller();
  if(!NSThread.isMainThread||address!=r->image+0x3869b8)return r->originalPublish(room,table,forward);
  if(!r->ready())return false;
  for(const auto &entry:r->clients){
    auto client=entry.first;auto network=static_cast<unsigned char *>(client)-8;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1193bf8||network[0x298]!=5)continue;
    if(reinterpret_cast<const void *(*)(const void *)>(r->image+0x7904e0)(client)!=room)continue;
    const void *translated=nullptr;void *handle=nullptr;unsigned slot=0;
    int result=sao_prepare_private_party_publish(r->routes,client,entry.second,r->identity,r->owner,room,table,r->image,address,
      ^BOOL{return r->ready();},&translated,&handle,&slot);
    if(result<0){++r->rejected;return false;}
    bool accepted=false;
    try{accepted=r->originalPublish(room,translated,forward);}catch(...){sao_release_private_party_properties(handle);throw;}
    sao_release_private_party_properties(handle);return accepted;
  }
  ++r->rejected;return false;
}
std::uint64_t actor(void *network,std::int32_t number){
  auto r=replacement();Depth depth(r);auto address=caller();
  auto value=r->originalActor(network,number);auto client=static_cast<unsigned char *>(network)+8;
  auto generation=NSThread.isMainThread?r->token(client):0;
  if(!generation||address!=r->image+0x38a9b0)return value;
  if(!r->ready())return 0;
  std::uint64_t translated=value;
  int result=sao_translate_private_party_actor(r->routes,client,generation,r->identity,r->owner,r->image,r->image+0x10d8c8,address,value,&translated);
  if(result<0){++r->rejected;return 0;}return translated;
}
void validatePeerProfileCallback(Runtime *r,const saomd::CoopPeerReply &callback,bool partyCache){
  auto callable=saomd::scoutRead<const void *>(&callback,24);
  if(!callable||saomd::scoutRead<std::uintptr_t>(callable,0)!=r->image+(partyCache?0x11be9d8:0x11b9888)||
     saomd::scoutRead<const void *>(callable,8)!=r->api)
    throw std::invalid_argument("Unexpected peer profile continuation");
}

void emitPeerProfiles(Runtime *r,const std::vector<saomd::PhotonPeerTeam> &teams,const saomd::CoopPeerReply &callback,
    NSDictionary *formation,bool progress,bool backups,bool town,const void *pvpNetwork,bool &called,bool includeLocalCastle=false){
  auto localUser=saomd::scoutRead<const void *>(r->api,0x60);
  if(!localUser||!r->ready()||!formation||![sao_read_original_formation_witness(r->image)isEqual:formation])
    throw std::invalid_argument("Formation changed during peer load");
  auto selected=saomd::scoutRead<std::uint32_t>(localUser,0x90);
  auto value=saomd::coopPeerProfilePayload(teams,r->local,selected,r->castleDraft.party&&!town&&!pvpNetwork,includeLocalCastle);
  NSMutableArray *delivered=[NSMutableArray array];
  for(const auto &team:teams){NSMutableArray *characters=[NSMutableArray array];
    for(auto c:team.characters)[characters addObject:@{@"id":@(c.id),@"master":@(c.master),@"level":@(c.level)}];
    [delivered addObject:@{@"owner":@(team.owner),@"town":@(town),@"name_present":@(!team.name.empty()),@"characters":characters}];}
  bool accepted=false;
  saomd::deliverCoopPeerProfiles([&](std::vector<void *> *profiles,bool ok,const std::string &message){
    if(called)throw std::runtime_error("Repeated peer callback");
    called=true;accepted=ok&&profiles&&profiles->size()==teams.size();
    if(accepted&&pvpNetwork&&teams.size()==1)sao_pvp_remember_peer_team(pvpNetwork,r->local,teams.front());
    callback(profiles,ok,message);
  },value.asMap(),reinterpret_cast<saomd::CoopPeerParser>(r->image+0x5b329c),progress,backups||!town,reinterpret_cast<void(*)()>(r->image+0x89140));
  if(!accepted)throw std::runtime_error("Original peer parser did not accept the complete roster");
  r->lastPeerDelivery=[delivered copy];r->peerProfileFailure.clear();++r->peerProfilesLoaded;
}

bool requestSocialProfiles(Runtime *r,void *driver,std::uint64_t uid,const std::vector<std::uint64_t> &ids,
    const saomd::CoopPeerReply &callback,bool progress,bool backups){
 if(!callback||!r->ready()||uid!=r->local||saomd::scoutRead<void *>(r->api,0x10)!=driver)return false;
 NSDictionary *formation=sao_read_original_formation_witness(r->image);
 auto user=saomd::scoutRead<const void *>(r->api,0x60);
 if(!formation||!user)return false;
 auto pending=std::make_shared<saomd::CoopPeerReply>(callback);
 if(r->pendingHTTP>=16)return false;
 ++r->pendingHTTP;
 NSMutableArray *nativeIds=[NSMutableArray arrayWithCapacity:ids.size()];
 for(auto id:ids)[nativeIds addObject:@(id)];
 [r->client requestSocialAction:@"profiles" input:@{@"user_ids":nativeIds}
  completion:^(NSDictionary *reply,NSError *error){
   --r->pendingHTTP;
   if(!r->ready()||r->local!=uid||saomd::scoutRead<void *>(r->api,0x10)!=driver||
      saomd::scoutRead<const void *>(r->api,0x60)!=user)return;
   NSArray *profiles=reply[@"profile"];
   if(error||![profiles isKindOfClass:NSArray.class]||profiles.count>nativeIds.count||
      ![sao_read_original_formation_witness(r->image)isEqual:formation]){
    (*pending)(nullptr,false,std::string());return;
   }
   const auto selected=saomd::scoutRead<std::uint32_t>(user,0x90);
   if(!selected){(*pending)(nullptr,false,std::string());return;}
   NSMutableArray *output=[NSMutableArray arrayWithCapacity:profiles.count];
   NSMutableSet *seen=[NSMutableSet setWithCapacity:profiles.count];
   auto master=reinterpret_cast<void *(*)()>(r->image+0x66409c)();
   for(NSDictionary *profile in profiles){
    if(![profile isKindOfClass:NSDictionary.class]||
       ![profile[@"info"] isKindOfClass:NSDictionary.class]||
       ![profile[@"character"] isKindOfClass:NSDictionary.class]){
     (*pending)(nullptr,false,std::string());return;
    }
    NSMutableDictionary *info=[profile[@"info"] mutableCopy];
    NSNumber *idValue=info[@"id"];
    auto character=profile[@"character"];
    if(!idValue||![nativeIds containsObject:idValue]||[seen containsObject:idValue]||
       ![character[@"user_id"] isEqual:idValue]||![character[@"id"] isKindOfClass:NSNumber.class]||
       ![character[@"master_character_id"] isKindOfClass:NSNumber.class]||!master||
       !reinterpret_cast<const void *(*)(void *,std::uint32_t)>(r->image+0x554c8)(master,[character[@"master_character_id"] unsignedIntValue])){
     (*pending)(nullptr,false,std::string());return;
    }
    [seen addObject:idValue];
    info[@"current_party_id"]=@(selected);
    [output addObject:@{@"info":info,@"character":character,@"equipment":@[],@"sub_character":@[]}];
   }
   if(!output.count){
    std::vector<void *> empty;
    (*pending)(&empty,true,std::string());
    return;
   }
   bool called=false;
   try{
    const auto response=saomd::nativeJSONMap(@{@"profile":output});
    saomd::deliverCoopPeerProfiles([&](std::vector<void *> *rows,bool ok,const std::string &message){
     called=true;(*pending)(rows,ok,message);
    },response.asMap(),reinterpret_cast<saomd::CoopPeerParser>(r->image+0x5b329c),progress,backups,
     reinterpret_cast<void(*)()>(r->image+0x89140));
   }catch(...){if(!called)(*pending)(nullptr,false,std::string());}
  }];
 return true;
}

bool loadSocialProfiles(Runtime *r,void *driver,std::uint64_t uid,const std::vector<std::uint64_t> &ids,
    const saomd::CoopPeerReply &callback,bool progress,bool backups,bool search=false){
 if(!callback)return false;
 if(search){
  const auto closure=saomd::scoutRead<const void *>(&callback,24);
  if(!closure||saomd::scoutRead<std::uintptr_t>(closure,0)!=r->image+0x11b97f8||
     saomd::scoutRead<void *>(closure,8)!=r->api)return false;
 }else try{validatePeerProfileCallback(r,callback,false);}catch(...){return false;}
 return requestSocialProfiles(r,driver,uid,ids,callback,progress,backups);
}

bool deliverCompletedPvpPeerProfile(Runtime *r,void *driver,std::uint64_t uid,const std::vector<std::uint64_t> &ids,
    const saomd::CoopPeerReply &callback,bool progress,bool backups,bool partyCache){
  saomd::PhotonPeerTeam team;
  if(ids.size()!=1||!callback||!r->ready()||uid!=r->local||saomd::scoutRead<void *>(r->api,0x10)!=driver||
     !sao_pvp_completed_peer_team(r->api,uid,ids.front(),team))return false;
  bool called=false;
  try{
    validatePeerProfileCallback(r,callback,partyCache);
    emitPeerProfiles(r,{team},callback,sao_read_original_formation_witness(r->image),progress,backups,false,nullptr,called);
    ++r->completedPvpPeerProfiles;
  }catch(...){
    r->peerProfileFailure="completed-pvp-peer-delivery-rejected";
    ++r->pvpPeerProfileUnavailable;
    if(!called)callback(nullptr,false,std::string());
  }
  return true;
}

bool deliverPeerProfiles(Runtime *r,void *driver,std::uint64_t uid,const std::vector<std::uint64_t> &ids,
    const saomd::CoopPeerReply &callback,bool progress,bool backups,void *network,void *sdk,bool town,bool scene,bool partyCache,bool pvp=false){
  bool called=false;
  try{
    if(!callback||!r->ready()||uid!=r->local||saomd::scoutRead<void *>(r->api,0x10)!=driver||
       saomd::scoutRead<std::uint32_t>(sdk,0x1b0)!=15||
       !static_cast<saomd::PhotonClientRoutes *>(r->routes)->ownsNativeIdentity({sdk,r->token(sdk)},r->api,r->local,r->local))
      throw std::invalid_argument("Peer request is outside the current native room");
    validatePeerProfileCallback(r,callback,partyCache);
    NSDictionary *formation=[sao_read_original_formation_witness(r->image)copy];
    auto room=reinterpret_cast<const void *(*)(const void *)>(r->image+0x7904e0)(sdk);if(!room||!formation)throw std::invalid_argument("Peer room unavailable");
    auto f=r->playerProperties();
    auto master=reinterpret_cast<void *(*)()>(r->image+0x66409c)();if(!master)throw std::invalid_argument("Original masters unavailable");
    std::vector<saomd::PhotonPeerTeam> teams;
    const bool castleLobby=scene&&!town&&!pvp&&r->castleDraft.party&&r->controller.active();
    bool includedLocal=false;
    bool beforeSlots=false;
    for(auto id:ids){
      if(castleLobby&&id==r->local){
        teams.push_back(r->localCastleTeam());
        includedLocal=true;
        continue;
      }
      auto number=town?saomd::photonRoomPeerActor(network,id,r->local):saomd::admittedPhotonActor(network,id,r->local);
      // Quest Board builds its request from the room's actor vector before
      // host slots settle. This grants only profile rendering. The SDK room
      // player, uid property and original UID-to-actor getter must still agree.
      if(!number&&scene){number=saomd::photonRoomPeerActor(network,id,r->local);beforeSlots=number!=0||beforeSlots;}
      if(!number&&!town)return false;
      if(!number)throw std::invalid_argument("Peer was not admitted");
      // Independent original lookups must agree with the bounded vector witness.
      if(reinterpret_cast<std::uint32_t(*)(const void *,std::uint64_t)>(r->image+0x10e560)(network,id)!=number)throw std::invalid_argument("Peer actor changed");
      auto player=reinterpret_cast<const void *(*)(const void *,std::uint32_t)>(r->image+0x79b328)(room,number);
      if(!player||reinterpret_cast<std::uint32_t(*)(const void *)>(r->image+0x79fa28)(player)!=number)throw std::invalid_argument("SDK peer absent");
      auto table=reinterpret_cast<const void *(*)(const void *)>(r->image+0x79fa38)(player);
      const char *uidKey="uid";auto field=f.find(table,&uidKey);auto claimed=field?f.scalar(field):nullptr;
      std::uint64_t observed=0;if(claimed)std::memcpy(&observed,claimed,8);
      saomd::PhotonPeerTeam team;if(!claimed||observed!=id)throw std::invalid_argument("Peer metadata owner mismatch");
      if(town){auto at=r->townPeers.find(id);if(at==r->townPeers.end()||at->second.client!=sdk||at->second.generation!=r->token(sdk))throw std::invalid_argument("Town snapshot changed");
        const auto &value=at->second.value;team.owner=id;team.characters[0]={value.character,value.master,value.level};if(!team.valid())throw std::invalid_argument("Town character unavailable");
        if(value.title&&reinterpret_cast<void *(*)(void *,std::uint32_t)>(r->image+0xb65c)(master,value.title))
          team.title=value.title;
        team.name=r->peerName(table);
        // Original Town compares the avatar name's CRC to snapshot key0x20
        // before making it visible. Wait for matching actor data on name drift.
        if(!team.name.empty()&&reinterpret_cast<std::uint32_t(*)(const char *,std::size_t)>(r->image+0x1b16c8)(team.name.data(),team.name.size())!=value.nameChecksum)
          throw std::invalid_argument("Town peer name checksum pending");}
      else if(!saomd::readPhotonPeerTeam(f,table,id,team,r->castleDraft.party&&!pvp))return false;
      else team.name=r->peerName(table);
      if(pvp&&team.name.empty())return false;
      for(auto c:team.characters)if(c.id&&!reinterpret_cast<const void *(*)(void *,std::uint32_t)>(r->image+0x554c8)(master,c.master))throw std::invalid_argument("Peer master absent");
      teams.push_back(team);
    }
    emitPeerProfiles(r,teams,callback,formation,progress,backups,town,pvp?network:nullptr,called,castleLobby);
    if(includedLocal)++r->castleLocalProfiles;
    if(town)++r->townProfiles;
    if(beforeSlots)++r->partyProfilesBeforeSlots;
  }catch(const std::exception &error){r->peerProfileFailure=std::string(error.what()).substr(0,160);++r->rejected;if(!called&&callback)callback(nullptr,false,std::string());}
  catch(...){r->peerProfileFailure="unclassified-native-peer-exception";++r->rejected;if(!called&&callback)callback(nullptr,false,std::string());}
  return true;
}

struct PendingPartyProfile {
  void *driver,*sdk;
  std::uint64_t uid,roomGeneration,clientGeneration;
  std::vector<std::uint64_t> ids;
  saomd::CoopPeerReply callback;
  bool progress,backups,scene,partyCache;
  std::uint64_t pvpPeer=0;
  std::string pvpRoom;
};
void finishPartyProfile(Runtime *r,std::shared_ptr<PendingPartyProfile> request,unsigned attempts){
  Depth depth(r);
  if(request->pvpPeer&&deliverCompletedPvpPeerProfile(r,request->driver,request->uid,request->ids,
       request->callback,request->progress,request->backups,request->partyCache)){
    --r->pendingPartyProfiles;
    return;
  }
  if((!request->pvpPeer&&!r->controller.matches(request->roomGeneration))||
     (request->sdk&&r->token(request->sdk)!=request->clientGeneration)||
     (request->pvpPeer&&sao_pvp_room_peer(static_cast<unsigned char *>(request->sdk)-8,r->local)!=request->pvpPeer)){
    --r->pendingPartyProfiles;
    return;
  }
  for(const auto &entry:r->clients){
    auto sdk=entry.first;
    if(request->sdk&&request->sdk!=sdk)continue;
    auto network=static_cast<unsigned char *>(sdk)-8;
    bool sameRoom=request->pvpPeer?*reinterpret_cast<const std::string *>(network+0x2a0)==request->pvpRoom:
      r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),entry.second)&&
      *reinterpret_cast<const std::string *>(network+0x2a0)==r->controller.room().room;
    if(saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1193bf8||network[0x298]!=5||
       saomd::scoutRead<std::uint32_t>(sdk,0x1b0)!=15||!sameRoom)continue;
    if(!deliverPeerProfiles(r,request->driver,request->uid,request->ids,request->callback,
       request->progress,request->backups,network,sdk,false,request->scene,request->partyCache,request->pvpPeer!=0))continue;
    --r->pendingPartyProfiles;
    return;
  }
  if(!attempts){
    --r->pendingPartyProfiles;++r->partyProfileTimeouts;
    r->peerProfileFailure="live-party-profile-timeout";
    request->callback(nullptr,false,std::string());
    return;
  }
  r->peerProfileFailure="waiting-for-live-party-profile";
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
    ++r->partyProfileRetries;
    finishPartyProfile(r,request,attempts-1);
  });
}
void peerProfiles(void *driver,const std::string &uri,const std::string &key,std::uint64_t uid,
    saomd::CoopPeerReply callback,bool progress,bool backups,bool third,bool fourth,bool fifth){
  auto r=replacement();Depth depth(r);auto ids=saomd::photonPeerRequest(uri,64);
  auto original=[&]{r->originalPeerProfiles(driver,uri,key,uid,std::move(callback),progress,backups,third,fourth,fifth);};
  const auto dispatcher=caller()-r->image;
  if(NSThread.isMainThread&&dispatcher==0x409320&&uri.size()>=22&&uri.size()<=23&&
     uri.compare(0,5,"user/")==0&&uri.compare(uri.size()-8,8,"/profile")==0){
   const auto text=uri.substr(5,uri.size()-13);
   if(text.front()!='0'&&text.find_first_not_of("0123456789")==std::string::npos){
    const auto id=std::stoull(text);
    if(id<=2147483647&&id!=r->local&&loadSocialProfiles(r,driver,uid,{id},callback,progress,backups,true))return;
   }
  }
  const bool partyCache=dispatcher==0x41e818;
  if(!NSThread.isMainThread||ids.empty()||
     (dispatcher!=0x4098c8&&!partyCache)){original();return;}
  // The original GameApi dispatcher has a frame record at x29. Its saved LR
  // identifies the PartyNetwork request even before the SDK actor map is ready.
  auto context=gum_interceptor_get_current_invocation()->cpu_context;
  const bool dispatcherFrame=context&&context->fp>=context->sp&&context->fp-context->sp==0x160;
  auto requestCaller=dispatcherFrame?saomd::scoutRead<std::uintptr_t>(reinterpret_cast<const void *>(context->fp),8):0;
  const auto source=requestCaller>=r->image?requestCaller-r->image:0;
  // Guild management loads applicants' profiles before it creates the
  // Accept and Deny rows. Use the social directory even in a live Town.
  if(dispatcher==0x4098c8&&source==0x36cb44){
    if(loadSocialProfiles(r,driver,uid,ids,callback,progress,backups))return;
    if(callback)callback(nullptr,false,std::string());
    return;
  }
  // The original Invite dialog requests the entire guild, including this player.
  // Its renderer skips the local user. Resolve the other members independently
  // of Photon admission so a guildmate can be invited before joining the room.
  if(dispatcher==0x4098c8&&source==0xf01ac){
    ++r->guildInviteRosterRequests;
    ids.erase(std::remove(ids.begin(),ids.end(),r->local),ids.end());
    if(!ids.empty()&&loadSocialProfiles(r,driver,uid,ids,callback,progress,backups))return;
    if(callback){
      std::vector<void *> empty;
      callback(ids.empty()?&empty:nullptr,ids.empty(),std::string());
    }
    return;
  }
  const bool scene=saomd::originalCoopPeerProfileScene(dispatcher,source);
  const bool castleLobby=scene&&r->castleDraft.party&&r->controller.active();
  const bool includesLocal=std::find(ids.begin(),ids.end(),r->local)!=ids.end();
  if(includesLocal&&!castleLobby){original();return;}
  if(castleLobby&&includesLocal&&ids.size()==1){
    bool called=false;
    try{
      if(!callback||!r->ready()||uid!=r->local||saomd::scoutRead<void *>(r->api,0x10)!=driver)
        throw std::invalid_argument("Castle profile owner unavailable");
      validatePeerProfileCallback(r,callback,partyCache);
      emitPeerProfiles(r,{r->localCastleTeam()},callback,sao_read_original_formation_witness(r->image),
        progress,backups,false,nullptr,called,true);
      ++r->castleLocalProfiles;
    }catch(const std::exception &error){
      r->peerProfileFailure=std::string(error.what()).substr(0,160);
      ++r->rejected;
      if(!called&&callback)callback(nullptr,false,std::string());
    }
    return;
  }
  const bool lobbyRequest=scene||(!partyCache&&source==0x387ec4);
  const bool pvpBattle=saomd::originalPvpBattlePeerProfileScene(dispatcher,source)&&sao_pvp_is_battle_result_context(r->image);
  if(saomd::originalPvpPeerProfileScene(dispatcher,source,pvpBattle)){
    r->lastPvpPeerCaller=source;
    if(pvpBattle&&deliverCompletedPvpPeerProfile(r,driver,uid,ids,callback,progress,backups,partyCache))return;
    for(const auto &entry:r->clients){
      auto sdk=entry.first;
      auto network=static_cast<unsigned char *>(sdk)-8;
      auto peer=sao_pvp_room_peer(network,r->local);
      if(!peer||ids.size()!=1||ids.front()!=peer||!callback||!r->ready()||
         uid!=r->local||saomd::scoutRead<void *>(r->api,0x10)!=driver)continue;
      if(r->pendingPartyProfiles>=8)break;
      r->lastPeerRequest=@[@(peer)];
      r->lastPartyProfileCaller=source;
      auto request=std::make_shared<PendingPartyProfile>(PendingPartyProfile{
        driver,sdk,uid,0,entry.second,std::move(ids),std::move(callback),progress,backups,true,partyCache,
        peer,*reinterpret_cast<const std::string *>(network+0x2a0)});
      ++r->pendingPartyProfiles;
      finishPartyProfile(r,request,40);
      return;
    }
    ++r->pvpPeerProfileUnavailable;
    r->peerProfileFailure="pvp-peer-profile-unavailable";
    if(callback)callback(nullptr,false,std::string());
    return;
  }
  if(partyCache&&!scene){original();return;}
  NSMutableArray *requested=[NSMutableArray array];for(auto id:ids)[requested addObject:@(id)];r->lastPeerRequest=[requested copy];
  auto queuePartyProfile=[&](void *sdk,std::uint64_t generation){
    if(!callback)return;
    if(r->pendingPartyProfiles>=8||uid!=r->local||!r->ready()||saomd::scoutRead<void *>(r->api,0x10)!=driver){
      callback(nullptr,false,std::string());return;
    }
    r->lastPartyProfileCaller=source;
    auto request=std::make_shared<PendingPartyProfile>(PendingPartyProfile{
      driver,sdk,uid,r->controller.generation(),generation,std::move(ids),std::move(callback),progress,backups,scene,partyCache});
    ++r->pendingPartyProfiles;
    finishPartyProfile(r,request,40);
  };
  bool pendingTown=false;
  void *townNetwork=nullptr,*townSDK=nullptr;
  for(const auto &entry:r->clients){
    auto sdk=entry.first;
    auto network=static_cast<unsigned char *>(sdk)-8;
    auto table=saomd::scoutRead<std::uintptr_t>(network,0);
    if(table==r->image+0x1193bf8&&r->controller.active()&&
       r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),entry.second)&&
       (lobbyRequest||saomd::photonPeerRequestBelongsToRoom(network,ids))){
      queuePartyProfile(sdk,entry.second);
      return;
    }
    if(lobbyRequest||table!=r->image+0x1099788||network[0x298]!=5)continue;
    const bool actors=std::all_of(ids.begin(),ids.end(),[&](auto id){return saomd::photonRoomPeerActor(network,id,r->local)!=0;});
    if(!actors)continue;
    pendingTown=true;
    const bool snapshots=std::all_of(ids.begin(),ids.end(),[&](auto id){
      auto at=r->townPeers.find(id);
      return at!=r->townPeers.end()&&at->second.client==sdk&&at->second.generation==entry.second;
    });
    if(snapshots){townNetwork=network;townSDK=sdk;}
  }
  if(lobbyRequest&&r->controller.active()){
    queuePartyProfile(nullptr,0);
    return;
  }
  if(townNetwork){
    deliverPeerProfiles(r,driver,uid,ids,callback,progress,backups,townNetwork,townSDK,true,false,false);
    return;
  }
  if(pendingTown||(!scene&&lobbyRequest)){
    r->peerProfileFailure="waiting-for-live-peer-profile";
    if(callback)callback(nullptr,false,std::string());
    return;
  }
  if(!partyCache&&!scene&&!lobbyRequest&&dispatcher==0x4098c8&&
     loadSocialProfiles(r,driver,uid,ids,callback,progress,backups))return;
  ++r->peerOfflineFallbacks;r->peerProfileFailure="no-admitted-room-offline-fallback";
  r->lastPeerOfflineCaller=source<0xdb0000?source:0;
  original();
}
void searchParty(void *driver,const std::string &uri,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,saomd::CoopSearchReply callback){
  auto r=replacement();Depth depth(r);auto callable=saomd::scoutRead<const void *>(&callback,24);
  if(!NSThread.isMainThread||!callable||saomd::scoutRead<std::uintptr_t>(callable,0)!=r->image+0x11b9cc8){r->originalSearch(driver,uri,key,uid,body,std::move(callback));return;}
  bool counted=false;
  try{
    if(caller()!=r->image+0x40c048||!r->ready()||uid!=r->local||!body.empty()||saomd::scoutRead<const void *>(callable,8)!=r->api||
       saomd::scoutRead<void *>(r->api,0x10)!=driver)throw std::invalid_argument("Search controller changed");
    auto selection=saomd::originalCoopSearchSelection(uri);auto generation=++r->searchGeneration;++r->pendingHTTP;counted=true;
    bool started=sao_request_original_coop_search(r->client,&callback,r->image,&selection,
      ^BOOL{return r->ready()&&r->searchGeneration==generation&&saomd::scoutRead<void *>(r->api,0x10)==driver;},
      ^(NSDictionary *,NSError *error){if(!error)++r->searches;--r->pendingHTTP;});
    if(started)return;
  }catch(...){++r->rejected;}
  if(counted)--r->pendingHTTP;if(callback)callback(nullptr,false);
}
void createParty(void *driver,const std::string &uri,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,CreateReply callback){
  auto r=replacement();Depth depth(r);auto callable=saomd::scoutRead<const void *>(&callback,24);
  if(!NSThread.isMainThread||!callable||saomd::scoutRead<std::uintptr_t>(callable,0)!=r->image+0x11b9998){r->originalCreate(driver,uri,key,uid,body,std::move(callback));return;}
  std::uint64_t generation=0;bool counted=false;
  ++r->createAttempts;r->createFields=static_cast<unsigned>(body.size());r->createCaller=caller()-r->image;r->createFailure="controller-context";
  r->createReason.clear();NSMutableDictionary *fields=[NSMutableDictionary dictionary];
  for(const char *name:{"quest_key","level","user_slot1_lock","user_slot2_lock","user_slot3_lock","master_event_id","comment","assets_version"}){
    for(const auto &entry:body)if(entry.first==name){
      NSMutableDictionary *field=[@{@"tag":@(entry.second.tag())}mutableCopy];
      if(entry.second.tag()==2||entry.second.tag()==3){std::uint32_t value;std::memcpy(&value,&entry.second,4);field[@"integer_bits"]=@(value);}
      fields[@(name)]=field;break;
    }
  }
  r->createFieldMetadata=[fields copy];
  try{
    if(caller()!=r->image+0x40ac74||uri!="quest-board"||!r->ready()||uid!=r->local||
       saomd::scoutRead<const void *>(callable,8)!=r->api||saomd::scoutRead<void *>(r->api,0x10)!=driver)throw std::invalid_argument("Create controller changed");
    r->createFailure="request-selection";auto selection=saomd::originalCoopCreateSelection(body);
    r->createFailure="ended-host-cleanup";r->prepareHostReplay();
    NSString *session=NSUUID.UUID.UUIDString.lowercaseString,*room=[NSString stringWithFormat:@"%05u",10000+arc4random_uniform(90000)];
    r->createFailure="controller-session";generation=r->controller.begin(room.UTF8String,session.UTF8String,true);++r->pendingHTTP;counted=true;
    r->createFailure="native-party-capture";
    bool started=sao_request_original_host_party(r->client,&callback,r->image,session,room,selection.quest,selection.difficulty,selection.level,&selection,
      ^BOOL{return r->ready()&&r->controller.matches(generation)&&saomd::scoutRead<void *>(r->api,0x10)==driver;},
      ^(NSDictionary *,NSError *error){
        if(error)r->createFailure="host-reply-or-native-delivery";else r->createFailure.clear();
        if(error&&r->controller.matches(generation))r->restoreCastleDraft();
        if(r->controller.finish(generation,!error)&&!error){++r->createdRooms;r->closeDirectorySession(r->controller.takeDestroyedClient());}
        --r->pendingHTTP;});
    if(started){r->createFailure="awaiting-host-reply";return;}
  }catch(const std::exception &error){r->createReason=std::string(error.what()).substr(0,160);++r->rejected;}
  catch(...){r->createReason="unclassified-native-exception";++r->rejected;}
  if(counted){r->controller.finish(generation,false);--r->pendingHTTP;}
  if(callback)callback(nullptr,false,-1);
}
void joinParty(void *driver,const std::string &uri,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,JoinReply callback){
  auto r=replacement();Depth depth(r);auto callable=saomd::scoutRead<const void *>(&callback,24);
  auto table=callable?saomd::scoutRead<std::uintptr_t>(callable,0):0;bool byKey=table==r->image+0x11b9e68;
  if(!NSThread.isMainThread||!callable||(!byKey&&table!=r->image+0x11b9d58)){r->originalJoin(driver,uri,key,uid,body,std::move(callback));return;}
  std::uint64_t generation=0;bool counted=false;
  try{
    if(caller()!=r->image+(byKey?0x40c464:0x40c264)||uri!="quest-board/join"||!r->ready()||uid!=r->local||
       saomd::scoutRead<const void *>(callable,8)!=r->api||saomd::scoutRead<void *>(r->api,0x10)!=driver)throw std::invalid_argument("Join controller changed");
    auto selected=saomd::originalCoopJoinRoom(body,byKey);NSString *room=@(selected.c_str()),*session=NSUUID.UUID.UUIDString.lowercaseString;
    generation=r->controller.begin(selected,session.UTF8String,false);++r->pendingHTTP;counted=true;
    // Original buttons send no quest/level. Zero/zero explicitly requests that
    // metadata from the validated room reply, never from the currently shown event.
    bool started=sao_request_original_coop_join(r->client,&callback,r->image,byKey,session,room,0,0,
      ^BOOL{return r->ready()&&r->controller.matches(generation)&&saomd::scoutRead<void *>(r->api,0x10)==driver;},
      ^(NSDictionary *,NSError *error){
        if(error&&r->controller.matches(generation))r->restoreCastleDraft();
        if(r->controller.finish(generation,!error)&&!error){++r->joinedRooms;r->closeDirectorySession(r->controller.takeDestroyedClient());}
        --r->pendingHTTP;});
    if(started)return;
  }catch(...){++r->rejected;}
  if(counted){r->controller.finish(generation,false);--r->pendingHTTP;}
  if(callback){std::string empty;callback(&empty,0,0,saomd::CoopDifficulty(0),false,-1);}
}
void updateParty(void *driver,const std::string &uri,const std::string &key,std::uint64_t uid,const saomd::NativeValueMap &body,saomd::CoopUpdateReply callback){
  auto r=replacement();Depth depth(r);
  auto callable=saomd::scoutRead<const void *>(&callback,24);
  if(!NSThread.isMainThread||!callable||saomd::scoutRead<std::uintptr_t>(callable,0)!=r->image+0x11b9b38||
     saomd::scoutRead<std::uint8_t>(callable,0x10)!=3){r->originalUpdate(driver,uri,key,uid,body,std::move(callback));return;}
  bool called=false;void *ackSDK=nullptr;++r->departureAttempts;r->departureFailure="owner-context";
  try{
    if(caller()!=r->image+0x40ba74||!r->ready()||uid!=r->local||saomd::scoutRead<const void *>(callable,8)!=r->api||
       saomd::scoutRead<void *>(r->api,0x10)!=driver)throw std::invalid_argument("Departure owner changed");
    r->departureFailure="native-ready-actors";
    auto party=saomd::scoutRead<const void *>(r->api,0xb8);void *sdk=nullptr;void *network=nullptr;
    for(const auto &entry:r->clients){auto n=static_cast<unsigned char *>(entry.first)-8;
      if(saomd::scoutRead<std::uintptr_t>(n,0)!=r->image+0x1193bf8||!saomd::originalCoopDepartureReady(n,party,r->local))continue;
      if(sdk)throw std::invalid_argument("Ambiguous departure room");sdk=entry.first;network=n;
    }
    if(!sdk||r->departureAcknowledged.count(sdk)||!reinterpret_cast<bool(*)(const void *)>(r->image+0x10e464)(network)||
       !static_cast<saomd::PhotonClientRoutes *>(r->routes)->ownsNativeIdentity({sdk,r->token(sdk)},r->api,r->local,r->local))throw std::invalid_argument("Original party is not ready to depart");
    r->departureFailure="room-and-team";
    const auto &room=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(network)+0x2a0);
    const auto &modelRoom=*reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(party)+0x50);
    if(room.size()!=5||room.find_first_not_of("0123456789")!=std::string::npos||room!=modelRoom||
       saomd::scoutRead<std::uint32_t>(party,0x20)!=std::stoul(room)||!r->publishSelectedTeam(sdk))throw std::invalid_argument("Departure room changed");
    if(saomd::scoutRead<const void *>(r->api,0xb8)!=party||!saomd::originalCoopDepartureReady(network,party,r->local))throw std::invalid_argument("Departure changed while publishing team");
    NSDictionary *history=nil;
    if(r->controller.active()&&r->controller.room().host&&r->controller.room().room==room&&
       r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),r->token(sdk))){
      NSMutableArray *peers=[NSMutableArray arrayWithCapacity:2];
      for(unsigned slot=2;slot<=3;++slot){
        const auto peer=saomd::scoutRead<std::uint64_t>(network,0x3a0+slot*24);
        if(peer)[peers addObject:@(peer)];
      }
      if(peers.count)history=@{@"room_number":@(room.c_str()),
        @"session_id":@(r->controller.room().session.c_str()),@"peer_ids":peers};
    }
    const auto event=saomd::conditionFreeCoopEvent(saomd::scoutRead<std::uint32_t>(party,0x80));
    if(event==450101||event==450201){
      if(!history)throw std::invalid_argument("Guild departure requires ready guildmates");
      const auto token=r->token(sdk),generation=r->controller.generation();
      auto pending=r->pendingCastleDepartures.find(sdk);
      if(pending!=r->pendingCastleDepartures.end()&&pending->second==token)
        throw std::invalid_argument("Guild departure already pending");
      auto reply=std::make_shared<saomd::NativeCallback>(&callback,reinterpret_cast<void *>(r->image+0x11b9b38));
      r->pendingCastleDepartures[sdk]=token;
      r->departureFailure="guild-departure-approval";
      auto loadout=r->castleLoadout();
      if(!loadout){r->pendingCastleDepartures.erase(sdk);throw std::invalid_argument("Guild departure loadout unavailable");}
      SAOReply acknowledge=^(NSDictionary *response,NSError *error){
        const auto entry=r->pendingCastleDepartures.find(sdk);
        if(entry==r->pendingCastleDepartures.end()||entry->second!=token)return;
        r->pendingCastleDepartures.erase(entry);
        if(!r->ready()||!r->controller.matches(generation)||r->token(sdk)!=token||
           saomd::scoutRead<const void *>(r->api,0xb8)!=party||saomd::scoutRead<void *>(r->api,0x10)!=driver)return;
        bool delivered=false;
        try{
          NSMutableArray *peers=[NSMutableArray arrayWithCapacity:2];
          for(unsigned slot=2;slot<=3;++slot){
            const auto peer=saomd::scoutRead<std::uint64_t>(network,0x3a0+slot*24);
            if(peer)[peers addObject:@(peer)];
          }
          if(error||![response[@"approved"] isEqual:@YES]||![peers isEqual:history[@"peer_ids"]]||![r->castleLoadout()isEqual:loadout]||
             !saomd::originalCoopDepartureReady(network,party,r->local))throw std::invalid_argument("Guild departure refused");
          r->departureAcknowledged.emplace(sdk,party);
          saomd::deliverOriginalCoopDeparture([&](void *p,bool ok,std::int32_t code,std::int32_t http){
            if(delivered)return;
            delivered=true;reply->invoke<void *,bool,std::int32_t,std::int32_t>(p,ok,code,http);
          },reinterpret_cast<saomd::CoopUpdateParser>(r->image+0x5b6110));
          if(delivered){r->departureFailure.clear();return;}
        }catch(...){++r->rejected;}
        if(!delivered){r->departureAcknowledged.erase(sdk);try{
          reply->invoke<void *,bool,std::int32_t,std::int32_t>(nullptr,false,-1,-1);
        }catch(...){++r->rejected;}}
      };
      [r->client requestSocialAction:@"guild-castle-ready" input:loadout completion:^(NSDictionary *response,NSError *error){
        if(error||![response[@"ready"]isEqual:@YES]||!r->controller.matches(generation)||r->token(sdk)!=token){
          acknowledge(nil,error);return;
        }
        [r->client requestSocialAction:@"guild-castle-depart" input:history completion:acknowledge];
      }];
      return;
    }
    if(history)[r->client requestSocialAction:@"record-coop-history" input:history completion:^(NSDictionary *,NSError *){}];
    r->departureFailure="original-acknowledgement";r->departureAcknowledged.emplace(sdk,party);ackSDK=sdk;
    saomd::deliverOriginalCoopDeparture([&](void *p,bool ok,std::int32_t code,std::int32_t http){
      if(called)throw std::runtime_error("Repeated departure callback");called=true;callback(p,ok,code,http);
    },reinterpret_cast<saomd::CoopUpdateParser>(r->image+0x5b6110));
    if(!called){r->departureAcknowledged.erase(sdk);throw std::runtime_error("Missing departure callback");}r->departureFailure.clear();
  }catch(...){++r->rejected;if(!called&&ackSDK)r->departureAcknowledged.erase(ackSDK);if(!called&&callback)callback(nullptr,false,-1,-1);}
}
bool send(void *sdk,std::uint8_t code,const void *packets,std::int16_t count,bool reliable,const void *options){
  auto r=replacement();Depth depth(r);auto token=NSThread.isMainThread?r->token(sdk):0;
  if(!token||caller()!=r->image+0x10d2d8)return r->originalSend(sdk,code,packets,count,reliable,options);
  if(!r->ready()||!packets||count<1||count>4096){++r->rejected;return false;}
  // Original queue is a contiguous array of72-byte SDK Hashtables. With the
  // mandatory native==wire binding this preserves the original packet bytes.
  // Never copy Android's array Object overload into a scalar sender field.
  const bool party=saomd::scoutRead<std::uintptr_t>(static_cast<unsigned char *>(sdk)-8,0)==r->image+0x1193bf8;
  unsigned loadAcknowledgements=0;
  for(int i=0;i<count;++i){auto packet=const_cast<unsigned char *>(static_cast<const unsigned char *>(packets))+i*72;
    if(sao_translate_photon_owned_sender(r->routes,sdk,token,r->identity,r->owner,packet,r->image)<0){
      if(party){
        ++r->battleSendRejected;r->lastBattleSendRejection=r->packetType(packet);
        // The native queue is cleared even when this whole batch is refused.
        r->battleLoadBlocked+=loadAcknowledgements;
        for(int j=i;j<count;++j)if(r->packetType(static_cast<const unsigned char *>(packets)+j*72)==0x43)++r->battleLoadBlocked;
      }
      ++r->rejected;return false;
    }
    if(party&&r->packetType(packet)==0x43)++loadAcknowledgements;
    if(!r->publishTown(sdk,packet)){++r->rejected;return false;}
  }
  auto accepted=r->originalSend(sdk,code,packets,count,reliable,options);
  if(accepted){r->outgoingPackets+=count;r->battleLoadSent+=loadAcknowledgements;}
  else r->battleLoadSDKRefused+=loadAcknowledgements;
  return accepted;
}
void entered(GumInvocationContext *ctx,gpointer data){
  auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
  auto invocation=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));*invocation={};
  if(!NSThread.isMainThread)return;
  invocation->entered=true;++r->depth;auto object=gum_invocation_context_get_nth_argument(ctx,0);
  invocation->object=object;
  if(tag->kind==Listen::CreateRoomName){
    auto network=reinterpret_cast<unsigned char *>(ctx->cpu_context->x[19]);auto sdk=network?network+8:nullptr;
    try{
      if(!network||saomd::scoutRead<std::uintptr_t>(network,0)!=r->image+0x1193bf8||!r->token(sdk)||!r->controller.active())return;
      auto party=saomd::scoutRead<const void *>(r->api,0xb8);if(!party)throw std::invalid_argument("Native host Party absent");
      const auto reserved=r->controller.room().room;
      if(!saomd::routeOriginalCoopCreate(r->ready(),r->controller.room().host,r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),r->token(sdk)),network[0x298],
        saomd::scoutRead<std::uint32_t>(party,0x20),saomd::scoutRead<std::uint64_t>(party,0x28),r->local,
        saomd::readNativeDarwinString(static_cast<const unsigned char *>(party)+0x50),reserved,
        saomd::readNativeDarwinString(network+0x2a0),saomd::readNativeDarwinString(network+0x340)))throw std::invalid_argument("Original host route witness failed");
      // After the original optional random-number branch, BEFORE its options,
      // public-number properties and SDK JString are constructed. Original
      // string assignment owns both copies; no native flag or slot is forced.
      auto assign=reinterpret_cast<void(*)(void *,const char *)>(r->image+0xdaf01c);
      assign(network+0x2a0,reserved.c_str());assign(network+0x340,reserved.c_str());
      if(saomd::readNativeDarwinString(network+0x2a0)!=reserved||saomd::readNativeDarwinString(network+0x340)!=reserved)throw std::runtime_error("Original room assignment failed");
      ++r->routedRoomNames;
    }catch(...){++r->roomNameRejected;}
  }else if(tag->kind==Listen::IncomingMessage){
    if(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx))!=r->image+0x10d9cc)return;
    auto network=reinterpret_cast<unsigned char *>(ctx->cpu_context->x[20]);if(!network)return;auto sdk=network+8;auto token=r->token(sdk);if(!token||!r->ready())return;
    auto packet=gum_invocation_context_get_nth_argument(ctx,1);auto actor=std::uint64_t(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,2)));
    const void *translated=nullptr;std::uint64_t translatedActor=actor,generation=0;
    auto decision=sao_begin_photon_incoming_message(r->messages,r->routes,sdk,token,r->identity,r->owner,object,packet,r->image,r->image+0x10d9cc,actor,&translatedActor,&translated,&generation);
    if(saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8){
      if(decision<0){++r->battleReceiveRejected;r->lastBattleReceiveRejection=r->packetType(packet);}
      else if(r->packetType(packet)==0x43){
        ++r->battleLoadReceived;
        if(actor!=r->local&&saomd::admittedPhotonActor(network,actor,r->local))++r->battleLoadFromPeer;
      }
    }
    if(decision<0){++r->rejected;return;}++r->incomingPackets;
    r->observeTown(network,sdk,token,packet,actor);
    if(decision==1){gum_invocation_context_replace_nth_argument(ctx,1,const_cast<void *>(translated));gum_invocation_context_replace_nth_argument(ctx,2,reinterpret_cast<void *>(translatedActor));invocation->generation=generation;}
  }else if(tag->kind==Listen::MessageDestructor){
    invocation->generation=sao_observe_photon_message_destructing(r->messages,object,r->image,reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx)));
  }else if(tag->kind==Listen::Frame){
    invocation->object=static_cast<unsigned char *>(object)+8;invocation->generation=r->token(invocation->object);if(invocation->generation)++r->frames;
  }else if(tag->kind==Listen::BaseConstructor){
    auto address=reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_return_address(ctx));
    if(address!=r->image+0x384604&&address!=r->image+0x36bd0)return;
    r->parents.push_back({object,address==r->image+0x36bd0});invocation->generation=1;
  }else if(tag->kind==Listen::Destructor){
    r->clearTown(object);
    auto pending=r->waiting.destroying(object);if(pending)r->waiting.destroyed(object,pending);
    invocation->generation=sao_observe_photon_client_destructing(r->routes,object,r->image+0x790a34);
  }else{
    invocation->object=static_cast<unsigned char *>(object)+8;invocation->generation=r->token(invocation->object);
    // Observe the actual native listener error, never an HTTP directory result.
    if(invocation->generation){
      auto status=static_cast<std::int32_t>(reinterpret_cast<std::uintptr_t>(gum_invocation_context_get_nth_argument(ctx,1)));
      if(tag->kind==Listen::ConnectReturn){
        ++r->connectionReturns;r->lastConnectError=status;if(status)++r->connectionFailures;
        r->lastConnectMessage=saomd::originalPhotonErrorText(gum_invocation_context_get_nth_argument(ctx,2));
        if(sao_observe_photon_client_return(r->routes,invocation->object,invocation->generation,1,status)&&status==0){++r->connected;r->connectionsSeen.insert(invocation->object);r->departureAcknowledged.erase(invocation->object);r->endedClients.erase(invocation->object);}
      }else{
        ++r->disconnectReturns;
        sao_pvp_room_disconnected(object);
        sao_observe_photon_client_return(r->routes,invocation->object,invocation->generation,2,0);
      }
    }
  }
}
void left(GumInvocationContext *ctx,gpointer data){
  auto tag=static_cast<Tag *>(data);auto r=tag->runtime;
  auto invocation=static_cast<Invocation *>(gum_invocation_context_get_listener_invocation_data(ctx,sizeof(Invocation)));
  if(!invocation->entered)return;
  if(tag->kind==Listen::IncomingMessage&&invocation->generation){
    if(!sao_observe_photon_message_constructed(r->messages,invocation->object,invocation->generation))++r->rejected;
  }else if(tag->kind==Listen::MessageDestructor&&invocation->generation){
    if(!sao_observe_photon_message_destructed(r->messages,invocation->object,invocation->generation))++r->rejected;
  }else if(tag->kind==Listen::Frame&&invocation->generation&&r->token(invocation->object)==invocation->generation){
    auto sdk=invocation->object;auto network=static_cast<unsigned char *>(sdk)-8;
    if(!r->controller.active()&&!r->controller.pending()&&network[0x298]==5&&
       saomd::scoutRead<std::uint32_t>(sdk,0x1b0)==15)
      sao_pvp_observe_room(network,r->local,YES);
    if(saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1099788&&network[0x298]!=5)r->clearTown(sdk);
    auto sdkState=saomd::scoutRead<std::uint32_t>(sdk,0x1b0);if(sdkState<r->observedSDKStates.size())++r->observedSDKStates[sdkState];
    // Original frame already ran (including its state machine and peer dispatch).
    // Repair bookkeeping only AFTER actual SDK disconnect/native cleanup. Never
    // force state9, erase native actors/Party or overwrite a selected formation.
    if(r->controller.active()&&!r->controller.pending()&&!r->controller.nativeLobbyBound()&&r->connectionsSeen.count(sdk)&&saomd::scoutRead<std::uintptr_t>(network,0)==r->image+0x1193bf8&&
       saomd::scoutRead<std::uint8_t>(network,0x298)==5&&saomd::scoutRead<std::uint32_t>(sdk,0x1b0)==15&&
       *reinterpret_cast<const std::string *>(network+0x2a0)==r->controller.room().room&&r->ready())
      r->controller.observeNativeLobby(r->controller.generation(),reinterpret_cast<std::uintptr_t>(sdk),invocation->generation);
    r->originalRoomEnded(network,sdk,invocation->generation);
    r->directoryHeartbeat(network);
    if(r->connectionsSeen.count(sdk)&&reinterpret_cast<void*(*)()>(r->image+0x3fbe0c)()==r->api&&
       saomd::originalCoopReturnClean(network,r->api,r->local)&&!r->endedClients.count(sdk)){
      if(sao_observe_photon_client_return(r->routes,sdk,invocation->generation,2,0)){
        r->endedClients.insert(sdk);r->departureAcknowledged.erase(sdk);++r->reconnectObservations;
      }
    }
  }else if(tag->kind==Listen::BaseConstructor&&invocation->generation){
    if(!r->parents.empty()&&r->parents.back().network==invocation->object)r->parents.pop_back();
  }else if(tag->kind==Listen::Destructor){
    if(invocation->generation&&sao_observe_photon_client_destructed(r->routes,invocation->object,invocation->generation)){
      sao_pvp_room_disconnected(static_cast<unsigned char *>(invocation->object)-8);
      r->closeDirectorySession(r->controller.originalClientDestroyed(reinterpret_cast<std::uintptr_t>(invocation->object),invocation->generation));
      r->retire(invocation->object,invocation->generation);
    }else r->denied.erase(invocation->object);
  }
  --r->depth;
}
template<class F>void replace(Runtime *r,std::uintptr_t offset,F callback,F &original){
  GumReplaceOptions options{};options.replacement_data=r;gpointer trampoline=nullptr;
  installDiagnostic.stage="replace-hook";installDiagnostic.offset=offset;
  auto result=gum_interceptor_replace(r->gum,reinterpret_cast<void *>(r->image+offset),reinterpret_cast<void *>(callback),&trampoline,&options);
  installDiagnostic.result=(int)result;
  if(result!=GUM_REPLACE_OK)throw std::runtime_error("Required signed replacement unavailable");
  r->replacements.push_back(offset);installDiagnostic.replacements=(unsigned)r->replacements.size();
  if(!trampoline)throw std::runtime_error("Original signed trampoline unavailable");
  original=reinterpret_cast<F>(trampoline);
}
}
extern "C" void *sao_install_photon_runtime(void *interceptor,uintptr_t image,SAOBackendClient *client,
    SAOStartupLedger *ledger,NSDictionary *identity,NSDictionary *profile,NSArray *mapping,BOOL(^ready)(void)){
  auto attempts=installDiagnostic.attempts+1;installDiagnostic=InstallDiagnostic{};installDiagnostic.attempts=attempts;installDiagnostic.image=image;installDiagnostic.stage="validate-input";installDiagnostic.alreadyInstalled=installed!=nullptr;
  if(!interceptor||!image||!client||!ledger||!identity||![profile isKindOfClass:NSDictionary.class]||
    ![profile[@"player"]isKindOfClass:NSDictionary.class]||![mapping isKindOfClass:NSArray.class]||!ready||!NSThread.isMainThread||installed){installDiagnostic.reason="invalid-input-or-existing-runtime";return nullptr;}
  Runtime *r=nullptr;
  try{
    r=new Runtime(static_cast<GumInterceptor *>(interceptor),image,client,ledger,identity,profile,mapping,ready);
    r->replacements.reserve(11);
    gum_interceptor_begin_transaction(r->gum);
    if(!sao_suspend_photon_prelude()){gum_interceptor_end_transaction(r->gum);throw std::runtime_error("Original SDK constructor still active");}
    try{
      replace(r,0x790650,construct,r->originalConstructor);replace(r,0x790dac,connect,r->originalConnect);
      replace(r,0x7925d8,region,r->originalRegion);replace(r,0x38545c,properties,r->originalProperties);
      replace(r,0x79ad3c,publish,r->originalPublish);replace(r,0x10d8c8,actor,r->originalActor);
      replace(r,0x1d92cc,peerProfiles,r->originalPeerProfiles);
      replace(r,0x665198,offline,r->originalOffline);
      replace(r,0x38b17c,setReady,r->originalReady);
      replace(r,0x1dcb5c,updateParty,r->originalUpdate);
      replace(r,0x1dcb58,createParty,r->originalCreate);replace(r,0x1dcb6c,joinParty,r->originalJoin);
      replace(r,0x1dcb68,searchParty,r->originalSearch);
      replace(r,0x10d538,send,r->originalSend);
      const std::uintptr_t offsets[]={0x10c6e8,0x10dab0,0x10db98,0x790a34,0x1b177c,0x1b178c,0x10d0f0,0x38499c};
      for(unsigned i=0;i<8;++i){
        r->tags[i]={r,static_cast<Listen>(i)};r->listeners[i]=gum_make_call_listener(entered,left,&r->tags[i],nullptr);
        installDiagnostic.stage="attach-listener";installDiagnostic.offset=offsets[i];
        auto attached=r->listeners[i]?gum_interceptor_attach(r->gum,reinterpret_cast<void *>(image+offsets[i]),r->listeners[i],nullptr):GUM_ATTACH_WRONG_SIGNATURE;
        installDiagnostic.result=(int)attached;
        if(attached!=GUM_ATTACH_OK)throw std::runtime_error("Required signed listener unavailable");
        ++installDiagnostic.listeners;
      }
    // Accept only actual pre-owner constructor observations already configured
    // for this private deployment, still idle, with the now-verified native UID.
    for(const auto &observation:sao_prepared_photon_clients()){
      r->denied.insert(observation.client);
      auto network=observation.listener;auto table=saomd::scoutRead<std::uintptr_t>(network,0);
      bool idle=table==image+(observation.town?0x1099788:0x1193bf8)&&saomd::preparedPhotonIdle(saomd::scoutRead<std::uint8_t>(network,0x298),saomd::scoutRead<std::uint32_t>(observation.client,0x1b0),reinterpret_cast<const std::string *>(static_cast<unsigned char *>(network)+0x2a0)->empty());
      auto token=sao_adopt_prepared_photon_client(r->routes,&observation,identity,r->owner,r->api,r->local,r->proof(),idle);
      if(token){r->clients.emplace(observation.client,token);r->denied.erase(observation.client);++r->preparedAdoptions;}else ++r->preparedDeferred;
    }
    }catch(...){
      // Revert the queued partial install BEFORE committing the transaction.
      // No other native thread may observe a half-installed route dispatcher.
      for(auto offset:r->replacements)gum_interceptor_revert(r->gum,reinterpret_cast<void *>(image+offset));
      for(auto listener:r->listeners)if(listener)gum_interceptor_detach(r->gum,listener);
      static_cast<saomd::PhotonClientRoutes *>(r->routes)->discardUnactivated();
      r->clients.clear();r->denied.clear();
      r->replacements.clear();
      sao_resume_photon_prelude();gum_interceptor_end_transaction(r->gum);throw;
    }
    gum_interceptor_end_transaction(r->gum);r->active=true;installed=r;installDiagnostic.stage="active";installDiagnostic.offset=0;return r;
  }catch(const std::exception &error){installDiagnostic.reason=error.what();if(r){r->rollback();delete r;}return nullptr;}
   catch(...){installDiagnostic.reason="unknown-native-install-error";if(r){r->rollback();delete r;}return nullptr;}
}
extern "C" NSString *sao_guild_coop_session(uint32_t nativePartyNumber){
 auto r=installed;
 if(!NSThread.isMainThread||!r||!r->ready()||!r->controller.active()||
    !r->controller.nativeLobbyBound()||!nativePartyNumber)return nil;
 const auto &room=r->controller.room();
 if(std::strtoul(room.room.c_str(),nullptr,10)!=nativePartyNumber)return nil;
 return @(room.session.c_str());
}
extern "C" BOOL sao_prepare_guild_castle_formation(uint32_t quest){
 auto r=installed;
 if(!NSThread.isMainThread||!r)return NO;
 try{return r->prepareCastleDraft(quest);}catch(...){return NO;}
}
extern "C" BOOL sao_is_guild_castle_formation(const void *api,const void *party){
 auto r=installed;
 return NSThread.isMainThread&&r&&r->api==api&&party&&party==r->castleDraft.party&&r->controller.active();
}
extern "C" BOOL sao_can_edit_guild_castle_formation(){
 auto r=installed;
 return NSThread.isMainThread&&r&&r->castleDraft.party&&!r->castleDraft.locked&&r->controller.nativeLobbyBound();
}
extern "C" void sao_publish_guild_castle_formation(){
 auto r=installed;
 if(!NSThread.isMainThread||!r||!r->castleDraft.party||!r->ready())return;
 for(const auto &[sdk,token]:r->clients){
  if(!r->controller.belongsTo(reinterpret_cast<std::uintptr_t>(sdk),token))continue;
  ++r->castleReadyRequests[sdk];
  r->originalReady(static_cast<unsigned char *>(sdk)-8,false);
  if(!r->publishSelectedTeam(sdk))++r->rejected;
  return;
 }
}
extern "C" int sao_saved_floor_formation(const void *api,uint32_t *slots){
 auto r=installed;
 if(!NSThread.isMainThread||!r||r->api!=api||!slots)return 0;
 if(!r->castleDraft.party){
  if(!r->emptyFloorParty||r->floorParty()!=r->emptyFloorParty)return 0;
  const std::array<std::uint32_t,6> empty{};
  return std::memcmp(static_cast<const unsigned char *>(r->emptyFloorParty)+0x10,empty.data(),sizeof(empty))==0?-1:0;
 }
 if(!r->castleDraft.hadParty)return -1;
 std::copy(r->castleDraft.saved.begin(),r->castleDraft.saved.end(),slots);
 return 1;
}
extern "C" NSArray<NSNumber *> *sao_guild_castle_battle_members(uint32_t quest){
 auto r=installed;
 if(!NSThread.isMainThread||!r||r->castleDraft.quest!=quest||!r->ready())return nil;
 try{
  const auto row=r->castleFormation();
  if(!row.characters[0])return nil;
  NSMutableArray *members=[NSMutableArray arrayWithCapacity:3];
  for(const auto id:row.characters)if(id)[members addObject:@(id)];
  return [members copy];
 }catch(...){return nil;}
}
extern "C" uint32_t sao_guild_castle_invite_event(){
 auto r=installed;
 if(!NSThread.isMainThread||!r||!r->ready()||!r->controller.nativeLobbyBound()||!r->controller.room().host||
    !r->castleDraft.party)return 0;
 return saomd::conditionFreeCoopEvent(r->castleDraft.quest);
}
extern "C" NSDictionary *sao_guild_castle_invite_context(uint32_t event){
 if(!event||sao_guild_castle_invite_event()!=event)return nil;
 auto r=installed;
 const auto &room=r->controller.room();
 return @{@"session_id":@(room.session.c_str()),@"room_number":@(room.room.c_str())};
}
extern "C" BOOL sao_load_castle_invite_profiles(NSArray<NSNumber *> *members,void (^completion)(BOOL)){
 auto r=installed;
 if(!NSThread.isMainThread||!r||!completion||!members.count||members.count>9||
    !r->castleDraft.party||!r->controller.nativeLobbyBound()||!r->controller.room().host)return false;
 std::vector<std::uint64_t> ids;
 for(NSNumber *member in members){
  if(![member isKindOfClass:NSNumber.class])return false;
  auto id=member.unsignedLongLongValue;
  if(id<100000000||id>INT32_MAX||id==r->local||std::find(ids.begin(),ids.end(),id)!=ids.end())return false;
  ids.push_back(id);
 }
 void (^finished)(BOOL)=[completion copy];
 auto reply=[finished,r,ids](std::vector<void *> *profiles,bool ok,const std::string &message){
  if(ok&&profiles&&!profiles->empty()){
   // Original fetchUserProfiles continuation writes the standard peer cache
   // used by the Guild Member list. The popup owns completion of its load.
   struct ProfileCache {
    const void *unused;const void *api;std::vector<std::uint64_t> ids;std::string event;bool dungeon;
   } cache{nullptr,r->api,ids,"GameApiEvent::castleInviteProfilesLoaded",false};
   static_assert(offsetof(ProfileCache,ids)==0x10&&offsetof(ProfileCache,event)==0x28&&offsetof(ProfileCache,dungeon)==0x40);
   reinterpret_cast<void(*)(void *,std::vector<void *> **,const bool *,const std::string *)>(r->image+0x42cca8)
    (&cache,&profiles,&ok,&message);
  }
  finished(ok&&profiles&&profiles->size()==ids.size());
 };
 return requestSocialProfiles(r,saomd::scoutRead<void *>(r->api,0x10),r->local,ids,reply,false,false);
}
extern "C" NSDictionary *sao_photon_runtime_install_status(){
 if(!NSThread.isMainThread)return nil;
 return @{@"sdk_functions":sao_private_photon_functions_status(installDiagnostic.image)?:@{},@"stage":[NSString stringWithUTF8String:installDiagnostic.stage.c_str()]?:@"",@"reason":[NSString stringWithUTF8String:installDiagnostic.reason.c_str()]?:@"",
  @"attempts":@(installDiagnostic.attempts),@"hook_offset":[NSString stringWithFormat:@"0x%llx",(unsigned long long)installDiagnostic.offset],@"hook_result":@(installDiagnostic.result),
  @"replacements":@(installDiagnostic.replacements),@"listeners":@(installDiagnostic.listeners),@"existing_runtime":@(installDiagnostic.alreadyInstalled)};
}
extern "C" BOOL sao_uninstall_photon_runtime(void *runtime){
  auto r=static_cast<Runtime *>(runtime);
  if(!r||r!=installed||!NSThread.isMainThread||r->depth.load()||r->pendingHTTP||r->pendingPartyProfiles||r->controller.active()||!r->parents.empty()||!r->clients.empty()||!r->denied.empty()||!sao_photon_message_scopes_empty(r->messages))return NO;
  r->rollback();if(!gum_interceptor_flush(r->gum))return NO;installed=nullptr;delete r;return YES;
}
extern "C" BOOL sao_refresh_photon_runtime_profile(void *runtime,NSDictionary *profile,NSArray *mapping){
  auto r=static_cast<Runtime *>(runtime);
  if(!r||r!=installed||!NSThread.isMainThread||!r->active||r->depth.load()||r->controller.active()||r->pendingHTTP||r->pendingPartyProfiles)return NO;
  try{
    NSDictionary *state=[r->ledger snapshotForOwner:r->owner[@"player_id"]];
    if(!r->proof()||![[r->client existingPublicOwner:nil]isEqual:r->owner]||![state[@"enrollment"]isEqual:r->enrollment]||
       ![@[@"ACCOUNT_BOUND",@"COMPLETE"]containsObject:state[@"phase"]]||
       reinterpret_cast<void *(*)()>(r->image+0x3fbe0c)()!=r->api||saomd::scoutRead<std::uint64_t>(r->api,0x80)!=r->local||
       !sao_read_original_formation_witness(r->image))return NO;
    auto rows=saomd::readScoutRoster(r->api,reinterpret_cast<saomd::ScoutMasterGetter>(r->image+0x900c),reinterpret_cast<saomd::ScoutLevelGetter>(r->image+0xcc74));
    if(!SAORefreshPhotonOwnedRoster(profile,mapping,r->owner,r->local,SAOMultiplayerWireUserID(r->identity,r->owner),rows,r->ownedIDs))return NO;
    ++r->ownedRosterRefreshes;return YES;
  }catch(...){return NO;}
}
extern "C" NSDictionary *sao_photon_runtime_status(void *runtime){
  auto r=static_cast<Runtime *>(runtime);if(!r||r!=installed||!NSThread.isMainThread)return nil;
  auto coop=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image),0x1557f30);
  bool tracked=coop&&saomd::scoutRead<std::uintptr_t>(coop,0)==r->image+0x1193bf8&&r->token(const_cast<unsigned char *>(static_cast<const unsigned char *>(coop))+8);
  auto town=saomd::scoutRead<const void *>(reinterpret_cast<const void *>(r->image),0x15576f0);
  bool townValid=town&&saomd::scoutRead<std::uintptr_t>(town,0)==r->image+0x1099788;
  auto townSDK=townValid?const_cast<unsigned char *>(static_cast<const unsigned char *>(town))+8:nullptr;
  bool coopValid=coop&&saomd::scoutRead<std::uintptr_t>(coop,0)==r->image+0x1193bf8;
  NSMutableDictionary *sdkStates=[NSMutableDictionary dictionary];for(unsigned i=0;i<r->observedSDKStates.size();++i)if(r->observedSDKStates[i])sdkStates[[NSString stringWithFormat:@"%u",i]]=@(r->observedSDKStates[i]);
  return @{@"original_town_client_present":@(townValid),@"original_town_client_tracked":@(townSDK&&r->token(townSDK)),@"original_town_network_state":@(townValid?saomd::scoutRead<std::uint8_t>(town,0x298):0),@"original_town_schedule_active":@(townValid&&saomd::scoutRead<std::uint8_t>(town,0x360)),@"readiness_failure":[NSString stringWithUTF8String:r->readinessFailure.c_str()]?:@"",@"constructor_admission_waiting":@(r->waiting.live().size()),@"denied_sdk_connects":@(r->deniedConnects),@"profile_pending_connects":@(r->notReadyConnects),@"untracked_sdk_connects":@(r->untrackedConnects),@"prepared_sdk_adoptions":@(r->preparedAdoptions),@"prepared_sdk_deferred":@(r->preparedDeferred),@"owned_wallet_display_reads":@(r->walletReads),@"private_lobby_connects":@(r->lobbyConnects),@"existing_coop_sdk_tracked":@(tracked),@"sdk_connect_calls":@(r->sdkConnectCalls),@"hooks_installed":@(r->active),@"hook_count":@22,@"native_clients":@(r->clients.size()),
    @"original_tutorial_clear_reads":@(r->tutorialClearReads),
    @"original_town_sdk_state":@(townSDK?saomd::scoutRead<std::uint32_t>(townSDK,0x1b0):0),
    @"original_coop_network_state":@(coopValid?saomd::scoutRead<std::uint8_t>(coop,0x298):0),@"original_coop_sdk_state":@(coopValid?saomd::scoutRead<std::uint32_t>(coop,8+0x1b0):0),
    @"original_coop_room_empty":@(coopValid&&reinterpret_cast<const std::string *>(static_cast<const unsigned char *>(coop)+0x2a0)->empty()),
    @"departure_attempts":@(r->departureAttempts),@"host_replay_recoveries":@(r->hostReplayRecoveries),@"departure_failure_stage":[NSString stringWithUTF8String:r->departureFailure.c_str()]?:@"",
    @"routed_host_room_names":@(r->routedRoomNames),@"host_room_name_rejections":@(r->roomNameRejected),
    @"connect_failure_stage":[NSString stringWithUTF8String:r->connectFailure.c_str()]?:@"",
    @"town_snapshots_published":@(r->townPublished),@"town_snapshots_received":@(r->townReceived),@"town_peer_profiles_loaded":@(r->townProfiles),@"town_metadata_rejections":@(r->townMetadataRejected),@"town_cached_peers":@(r->townPeers.size()),
    @"search_hook_installed":@(r->active),@"search_replies":@(r->searches),
    @"create_join_hooks_installed":@(r->active),@"created_rooms":@(r->createdRooms),@"joined_rooms":@(r->joinedRooms),
    @"create_attempts":@(r->createAttempts),@"create_field_count":@(r->createFields),@"create_caller_offset":@(r->createCaller),@"create_failure_stage":[NSString stringWithUTF8String:r->createFailure.c_str()]?:@"",
    @"create_failure_reason":[NSString stringWithUTF8String:r->createReason.c_str()]?:@"",@"create_public_fields":r->createFieldMetadata?:@{},
    @"sdk_connect_accepted":@(r->acceptedConnects),@"sdk_connect_refused":@(r->refusedConnects),@"native_connect_returns":@(r->connectionReturns),@"native_connect_failures":@(r->connectionFailures),@"last_native_connect_error":@(r->lastConnectError),@"native_disconnect_returns":@(r->disconnectReturns),@"sdk_region_attempts":@(r->regionAttempts),@"sdk_region_accepted":@(r->regionAccepted),@"observed_sdk_states":sdkStates,
    @"last_native_connect_message":[NSString stringWithUTF8String:r->lastConnectMessage.c_str()]?:@"",
    @"closed_directory_rooms":@(r->closedRooms),@"directory_cleanup_failures":@(r->cleanupFailures),@"pending_directory_requests":@(r->pendingHTTP),
    @"directory_heartbeats":@(r->heartbeats),
    @"owned_roster_refreshes":@(r->ownedRosterRefreshes),
    @"native_connect_successes":@(r->connected),@"rejected_calls":@(r->rejected),
    @"peer_team_publications":@(r->peerTeamsPublished),@"peer_profile_consumer_installed":@(r->active),@"peer_profiles_loaded":@(r->peerProfilesLoaded),
    @"guild_invite_roster_requests":@(r->guildInviteRosterRequests),@"castle_local_profiles":@(r->castleLocalProfiles),
    @"castle_formation_active":@(r->castleDraft.party!=nullptr),
    @"player_name_publication_failures":@(r->playerNamePublicationFailures),@"original_ready_resets":@(r->readyResets),@"original_ready_changes":@(r->readyChanges),
    @"peer_offline_fallbacks":@(r->peerOfflineFallbacks),@"last_peer_offline_caller":@(r->lastPeerOfflineCaller),
    @"last_party_profile_caller":@(r->lastPartyProfileCaller),@"party_profiles_before_slots":@(r->partyProfilesBeforeSlots),
    @"completed_pvp_peer_profiles":@(r->completedPvpPeerProfiles),@"pvp_peer_profile_unavailable":@(r->pvpPeerProfileUnavailable),
    @"last_pvp_peer_caller":@(r->lastPvpPeerCaller),
    @"pending_party_profiles":@(r->pendingPartyProfiles),@"party_profile_retries":@(r->partyProfileRetries),@"party_profile_timeouts":@(r->partyProfileTimeouts),
    @"peer_profile_failure":[NSString stringWithUTF8String:r->peerProfileFailure.c_str()]?:@"",
    @"last_peer_request":r->lastPeerRequest?:@[],@"last_peer_delivery":r->lastPeerDelivery?:@[],
    @"original_ready_hook_installed":@(r->active),
    @"original_departure_ack_hook_installed":@(r->active),@"departure_acknowledgements":@(r->departureAcknowledged.size()),
    @"battle_packet_hooks_installed":@(r->active),@"outgoing_packets":@(r->outgoingPackets),@"incoming_packets":@(r->incomingPackets),
    @"battle_load_packets_sent":@(r->battleLoadSent),@"battle_load_packets_received":@(r->battleLoadReceived),@"battle_load_packets_from_admitted_peer":@(r->battleLoadFromPeer),
    @"battle_load_packets_blocked":@(r->battleLoadBlocked),@"battle_load_packets_sdk_refused":@(r->battleLoadSDKRefused),
    @"battle_send_packet_rejections":@(r->battleSendRejected),@"battle_receive_packet_rejections":@(r->battleReceiveRejected),
    @"last_battle_send_packet_rejection_type":@(r->lastBattleSendRejection),@"last_battle_receive_packet_rejection_type":@(r->lastBattleReceiveRejection),
    @"original_frames":@(r->frames),@"ended_connection_observations":@(r->reconnectObservations),
    @"native_and_wire_uid_equal":@(r->local==SAOMultiplayerWireUserID(r->identity,r->owner)),
    @"startup_driver_hooks_installed":@NO,@"live_battle_verified":@NO};
}
