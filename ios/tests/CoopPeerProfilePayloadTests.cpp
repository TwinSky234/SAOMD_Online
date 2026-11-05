#include "../native/CoopPeerProfilePayload.hpp"
#include <cstdio>
#include <cstdlib>
static unsigned checks;static void require(bool n){if(!n)std::abort();++checks;}
static std::uint32_t integer(const saomd::NativeValue &v){require(v.tag()==2||v.tag()==3);std::uint32_t n;std::memcpy(&n,&v,4);return n;}
int main(){using namespace saomd;PhotonPeerTeam team{987654321,{{{3,35001,1},{0,0,0},{2,35001,80}}}};
 team.name="Test Adventurer";
 auto value=coopPeerProfilePayload({team},123456789,2);const auto &profiles=value.asMap().at("profile").asVector();require(profiles.size()==1);
 auto &row=profiles[0].asMap();require(integer(row.at("info").asMap().at("id"))==team.owner);
 require(integer(row.at("info").asMap().at("current_party_id"))==2);
 auto &name=row.at("info").asMap().at("name");require(name.tag()==9&&*static_cast<const std::string *>(name.data())==team.name);
 require(integer(row.at("character").asMap().at("master_character_id"))==35001);
 require(row.at("equipment").asVector().empty());const auto &backup=row.at("sub_character").asVector();require(backup.size()==1);
 require(integer(backup[0].asMap().at("slot_id"))==3&&integer(backup[0].asMap().at("character").asMap().at("level"))==80);
 auto copied=value;value=NativeValue();require(integer(copied.asMap().at("profile").asVector()[0].asMap().at("info").asMap().at("current_party_id"))==2);
 auto reject=[&](std::vector<PhotonPeerTeam> rows,std::uint64_t owner,std::uint32_t selected){bool failed=false;try{coopPeerProfilePayload(rows,owner,selected);}catch(const std::invalid_argument &){failed=true;}require(failed);};
 reject({},123456789,2);reject({team,team},123456789,2);reject({team},team.owner,2);reject({team},123456789,0);reject({team},1,2);
 team.name=std::string("Test\0Name",9);reject({team},123456789,2);
 team.name.clear();require(!coopPeerProfilePayload({team},123456789,2).asMap().at("profile").asVector()[0].asMap().at("info").asMap().count("name"));
 team.characters[2].id=3;reject({team},123456789,2);
 std::printf("PASS: %u original peer payload, backup-slot and selected-preference preservation assertions.\n",checks);
}
