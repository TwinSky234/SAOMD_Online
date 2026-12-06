// Emits only synthetic object bytes/pointers for offline original-CPU ABI checks.
#include "../native/NativeValue.hpp"
#include "../native/CharacterHydrationState.hpp"
#include <cstdio>
#include <set>
using V=saomd::NativeValue;
static bool first=true;
static std::set<const void *> emitted;
static void region(const void *p,std::size_t n) {
  if(!p||!n||!emitted.insert(p).second)return;
  std::printf("%s{\"address\":%llu,\"hex\":\"",first?"":",",static_cast<unsigned long long>(reinterpret_cast<std::uintptr_t>(p)));first=false;
  auto bytes=static_cast<const unsigned char *>(p);
  for(std::size_t i=0;i<n;++i)std::printf("%02x",bytes[i]);
  std::printf("\"}");
}
static void string(const std::string &s){region(&s,24);if(s.size()>22)region(s.data(),s.size()+1);}
static void value(const V &v);
static void map(const saomd::NativeValueMap &m) {
  region(&m,sizeof(m));
  void *buckets=nullptr;std::memcpy(&buckets,&m,8);region(buckets,m.bucket_count()*8);
  for(const auto &pair:m) {
    region(reinterpret_cast<const unsigned char *>(&pair)-16,56);
    string(pair.first);value(pair.second);
  }
}
static void value(const V &v) {
  if(v.tag()==9)string(*static_cast<const std::string *>(v.data()));
  else if(v.tag()==10){const auto &a=v.asVector();region(&a,24);region(a.data(),a.size()*16);for(const auto &x:a)value(x);}
  else if(v.tag()==11)map(v.asMap());
}
int main() {
  saomd::NativeValueMap m;
  m.emplace("diamond",V::signedInteger(14));m.emplace("amount",V::signedInteger(5));
  m.emplace("type",V::unsignedInteger(3));m.emplace("acknowledged",V::boolean(true));
  m.emplace("a_deliberately_long_key_for_original_string_hash",V::string("long values require a separately owned native string allocation"));
  m.emplace("data",V::vector({V::signedInteger(11),V::signedInteger(22)}));
  saomd::NativeValueMap inner;inner.emplace("level",V::signedInteger(90));m.emplace("current",V::map(std::move(inner)));
  saomd::NativeValueMap current;current.emplace("diamond",V::signedInteger(19));
  current.emplace("item",V::vector({}));current.emplace("title",V::vector({}));
  saomd::NativeValueMap normal;normal.emplace("id",V::signedInteger(1001));normal.emplace("ids",V::vector({V::signedInteger(1001)}));
  normal.emplace("rank_point",V::map({}));normal.emplace("received_rewards",V::map(current));normal.emplace("new_added_gift_count",V::signedInteger(0));
  m.emplace("normal_claim",V::map(std::move(normal)));
  current.emplace("received_gift_count",V::signedInteger(1));current.emplace("cannot_receive_gifts",V::vector({}));
  m.emplace("gift_claim",V::map(std::move(current)));
  saomd::NativeValueMap info;info.emplace("id",V::signedInteger(555001));info.emplace("type",V::signedInteger(2));
  info.emplace("name",V::string("Scout"));info.emplace("description",V::string("Registered Scout"));
  info.emplace("opened_at",V::signedInteger(0));info.emplace("closed_at",V::signedInteger(2147483647));info.emplace("step",V::signedInteger(0));
  info.emplace("step_type",V::vector({}));info.emplace("label_image",V::vector({}));info.emplace("button_image_path",V::string("/private/verified/banner.png"));
  saomd::NativeValueMap price;price.emplace("consume_type",V::signedInteger(1));price.emplace("consume_master_item_id",V::signedInteger(0));
  price.emplace("remain_limit_count",V::signedInteger(0));price.emplace("count_type",V::signedInteger(1));price.emplace("price",V::signedInteger(25));price.emplace("bonus_item_id",V::signedInteger(0));
  saomd::NativeValueMap banner;banner.emplace("info",V::map(std::move(info)));banner.emplace("item",V::vector({}));banner.emplace("price_list",V::vector({V::map(std::move(price))}));
  saomd::NativeValueMap scout;scout.emplace("lottery_list",V::vector({V::map(std::move(banner))}));scout.emplace("function_lock",V::vector({}));
  m.emplace("scout_list",V::map(std::move(scout)));
  saomd::NativeValueMap tutorial;tutorial.emplace("tutorial",V::vector({
    V::map({{"tutorial_type",V::signedInteger(3)},{"tutorial_version",V::signedInteger(1)},{"step",V::signedInteger(4)},{"clear_state",V::signedInteger(1)}}),
    V::map({{"tutorial_type",V::signedInteger(7)},{"tutorial_version",V::signedInteger(2)},{"step",V::signedInteger(8)},{"clear_state",V::signedInteger(1)}})}));
  tutorial.emplace("released_function",V::vector({}));tutorial.emplace("follow_count",V::signedInteger(0));tutorial.emplace("is_evaluation_enabled",V::boolean(false));
  m.emplace("tutorial_state",V::map(std::move(tutorial)));
  m.emplace("coop_join",V::map({{"data",V::map({{"room_name",V::string("43463")},
    {"slot_no",V::signedInteger(2)},{"quest_key",V::unsignedInteger(1002001)},{"quest_level",V::signedInteger(3)}})}}));
  m.emplace("coop_party",V::map({{"data",V::map({{"id",V::signedInteger(43463)},
    {"user_id",V::unsignedInteger(1)},{"room_name",V::string("")},{"room_key",V::string("43463")},
    {"status",V::signedInteger(1)},{"quest_key",V::unsignedInteger(1002001)},{"quest_level",V::signedInteger(3)},
    {"assets_version",V::string("")},{"user_slot1",V::unsignedInteger(1)},{"user_slot2",V::signedInteger(0)},
    {"user_slot3",V::signedInteger(0)},{"user_slot1_lock",V::signedInteger(0)},{"user_slot2_lock",V::signedInteger(0)},
    {"user_slot3_lock",V::signedInteger(0)},{"comment",V::string("")}})}}));
  saomd::NativeValueMap drawItem;
  for(const auto &p:std::vector<std::pair<std::string,int>>{{"master_data_id",35001},{"master_character_id",35001},{"user_data_id",96},{"id",96},
      {"character_replace_item_id",0},{"replace_item_amount",0},{"item_type",1},{"amount",1},{"total",1},{"animation_rarity",5},{"level",1}})
    drawItem.emplace(p.first,V::signedInteger(p.second));
  drawItem.emplace("is_new",V::boolean(true));drawItem.emplace("is_evolution",V::boolean(false));
  saomd::NativeValueMap draw;draw.emplace("items",V::vector({V::map(std::move(drawItem))}));draw.emplace("remain_resource",V::signedInteger(82));
  saomd::NativeValueMap drawRoot;drawRoot.emplace("data",V::map(std::move(draw)));m.emplace("scout_draw",V::map(std::move(drawRoot)));
  saomd::CharacterHydrationState hydration;
  hydration.evolutionGroups={11,12};hydration.colors={0};hydration.slots={{1,0,4,6}};
  hydration.dungeon={123,4,1,900};hydration.sorties={{7,2,1,600}};
  m.emplace("hydration_overlay",V::map(saomd::characterHydrationOverlay(hydration)));
  auto characterSave=saomd::characterHydrationOverlay(hydration);
  for(const auto &p:std::vector<std::pair<std::string,int>>{{"exp",1234},{"max_exp",5000},{"unlocked_limit_break_node_count",2},
      {"unlocked_ability_release_level",3},{"selected_illustration_number",1},{"selected_color_number",0},{"condition_status_main",258},{"condition_status_assist",516},
      {"ability_hp",101},{"ability_mp",102},{"ability_defense",103},{"ability_mental",104},{"ability_critical_chance",105},
      {"ability_movement_speed",106},{"ability_attack",107},{"ability_attack_speed",108}})characterSave.emplace(p.first,V::signedInteger(p.second));
  characterSave.emplace("is_used_restricted_item",V::boolean(true));
  characterSave.emplace("active_skill",V::vector({V::map({{"master_active_skill_id",V::unsignedInteger(1)},{"level",V::signedInteger(6)},{"disable_acceleration_skill",V::boolean(true)}})}));
  m.emplace("character_save_overlay",V::map(std::move(characterSave)));
  m.emplace("equipment_hydration",V::map({{"id",V::signedInteger(777)},
    {"master_equipment_id",V::signedInteger(1100011)},{"level",V::signedInteger(1)},{"favorite",V::signedInteger(1)}}));
  m.emplace("equipment_overlay",V::map({{"level",V::signedInteger(20)},{"favorite",V::signedInteger(0)}}));
  saomd::NativeValueMap userInfo;
  userInfo.emplace("name",V::string("iPhone Hero"));userInfo.emplace("comment",V::string("Original saved comment on the iPhone"));
  for(const auto &p:std::vector<std::pair<std::string,int>>{{"rank_point",12345},{"rank",9},{"max_following_count",100},{"party_capacity",5},
      {"current_party_id",2},{"gold",54321},{"max_equipment_count",300},{"level_rank_point",1111},{"necessary_rank_point",2222},
      {"bond_point",33},{"main_title_id",101},{"sub_title_id",202},{"max_follower_count",300},{"guild_id",0},{"dungeon_challenge_point",10}})
    userInfo.emplace(p.first,V::signedInteger(p.second));
  m.emplace("user_info_hydration",V::map(std::move(userInfo)));
  // Synthetic server-shaped quest records for execution by the unchanged
  // build609 RealDriver parser. Counts/objectives deliberately differ.
  auto level=[](int key,int difficulty,int plays,int clears,bool one,bool two,bool three){return V::map({
    {"area_id",V::signedInteger(1)},{"master_chapter_id",V::signedInteger(1)},
    {"quest_key",V::signedInteger(key)},{"level",V::signedInteger(difficulty)},
    {"playable",V::boolean(true)},{"play_count",V::signedInteger(plays)},
    {"clear_count",V::signedInteger(clears)},{"clear_rank",V::signedInteger(2)},
    {"clear_bonus_mission1",V::boolean(one)},{"clear_bonus_mission2",V::boolean(two)},
    {"clear_bonus_mission3",V::boolean(three)},{"bonus_campaign",V::map({})},
    {"play_count_in_day",V::signedInteger(1)}});};
  m.emplace("quest_progress",V::map({{"data",V::vector({V::map({{"world_id",V::signedInteger(1)},
    {"areas",V::vector({V::map({{"world_id",V::signedInteger(1)},{"master_chapter_id",V::signedInteger(1)},
      {"area_id",V::signedInteger(1)},{"new",V::boolean(false)},{"clear",V::boolean(true)},
      {"complete",V::boolean(false)},{"unknown",V::boolean(false)},{"playable",V::boolean(true)},
      {"can_play_hard",V::boolean(false)}})})},
    {"chapters",V::vector({V::map({{"master_chapter_id",V::signedInteger(1)},{"playable",V::boolean(true)}})})},
    {"quest_levels",V::vector({level(7,1,3,2,true,false,true),level(8,2,1,0,false,false,false)})},
    {"quests",V::vector({})}})})}}));
  m.emplace("town_promos",V::map({{"banners",V::vector({
    V::map({{"id",V::signedInteger(10)},{"position",V::signedInteger(2)},{"closed_at",V::signedInteger(1900000000)}}),
    V::map({{"id",V::signedInteger(15)},{"position",V::signedInteger(2)},{"closed_at",V::signedInteger(1900000100)}})})}}));
  for(int count:{1,11}){
    saomd::NativeValueVector weapons;
    for(int i=0;i<count;++i){
      saomd::NativeValueMap item;
      for(const auto &p:std::vector<std::pair<std::string,int>>{{"master_data_id",1300124},{"user_data_id",9+i},{"id",9+i},
          {"character_replace_item_id",0},{"replace_item_amount",0},{"item_type",2},{"amount",1},{"total",1},{"animation_rarity",4},{"level",1}})
        item.emplace(p.first,V::signedInteger(p.second));
      item.emplace("is_new",V::boolean(i==0));item.emplace("is_evolution",V::boolean(false));
      weapons.push_back(V::map(std::move(item)));
    }
    m.emplace(count==1?"weapon_draw_1":"weapon_draw_11",V::map({{"data",V::map({
      {"items",V::vector(std::move(weapons))},{"remain_resource",V::signedInteger(count==1?485:350)}})}}));
  }
  std::string queries[]={"diamond","amount","type","acknowledged","a_deliberately_long_key_for_original_string_hash","data","current","missing-key"};
  std::printf("{\"schema\":1,\"map\":%llu,\"queries\":[",static_cast<unsigned long long>(reinterpret_cast<std::uintptr_t>(&m)));
  for(int i=0;i<8;++i)std::printf("%s{\"key\":\"%s\",\"address\":%llu}",i?",":"",queries[i].c_str(),static_cast<unsigned long long>(reinterpret_cast<std::uintptr_t>(&queries[i])));
  std::printf("],\"regions\":[");map(m);for(const auto &q:queries)string(q);std::printf("]}\n");
}
