#include "../native/OwnedFooterUI.hpp"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
static unsigned checks;
static void require(bool value){++checks;if(!value)std::abort();}
struct Node {bool visible=true,touch=false;};
int main(){
 for(const auto &entry:saomd::ownedFooterEntries){
  require(saomd::ownedFooterSceneAvailable(true,entry.scene,true,false,entry.release,true,false));
  require(!saomd::ownedFooterSceneAvailable(false,entry.scene,true,false,entry.release,true,false));
  require(!saomd::ownedFooterSceneAvailable(true,entry.scene,false,false,entry.release,true,false));
  require(saomd::ownedFooterSceneAvailable(true,entry.scene,true,true,entry.release,true,false)==(entry.scene==20));
  require(saomd::ownedFooterSceneAvailable(true,entry.scene,true,false,entry.release,true,true)==(entry.scene==21||entry.scene==23));
 }
 require(saomd::ownedFooterSceneAvailable(true,20,true,false,8,false,false));
 require(saomd::ownedFooterSceneAvailable(true,22,true,false,6,false,false));
 require(!saomd::ownedFooterSceneAvailable(true,24,true,false,2,false,false));
 require(!saomd::ownedFooterSceneAvailable(true,20,true,false,6,true,false));
 require(!saomd::ownedFooterSceneAvailable(true,18,true,false,0,true,false));
 require(!saomd::ownedFooterSceneAvailable(true,23,true,false,1,true,false));
 std::map<std::string,Node> nodes;
 for(const auto &entry:saomd::ownedFooterEntries){if(entry.icon)nodes.emplace(entry.icon,Node{});nodes.emplace(entry.button,Node{});require(entry.release!=1&&entry.release!=17);}
 const std::vector<unsigned> savedFormation{2,51,62,73};auto before=savedFormation;
 unsigned queries=0,updates=0;void *root=&nodes;
 auto available=[&](unsigned scene,unsigned){++queries;return scene!=22;};
 auto find=[&](void *r,const char *name)->void *{require(r==root);auto i=nodes.find(name);return i==nodes.end()?nullptr:&i->second;};
 auto visible=[&](void *p,bool value){++updates;static_cast<Node *>(p)->visible=value;};
 auto touch=[&](void *p,bool value){++updates;static_cast<Node *>(p)->touch=value;return true;};
 require(saomd::refreshOwnedFooter(false,root,available,find,visible,touch)==0);require(queries==0&&updates==0);
 require(saomd::refreshOwnedFooter(true,nullptr,available,find,visible,touch)==0);require(queries==0&&updates==0);
 require(saomd::refreshOwnedFooter(true,root,available,find,visible,touch)==5);
 require(nodes.at("icon_lock_equipment_lottery").visible&&!nodes.at("button_equipment_lottery").touch);
 require(!nodes.at("icon_lock_coop_party").visible&&nodes.at("button_coop_party").touch);
 require(nodes.at("button_character_lottery").touch&&savedFormation==before);
 require(!nodes.at("icon_lock_home_shop").visible&&nodes.at("button_home_shop").touch);
 nodes.erase("icon_lock_ability_board");nodes.erase("button_ability_board");
 require(saomd::refreshOwnedFooter(true,root,available,find,visible,touch)==4);
 auto denied=[](unsigned,unsigned){return false;};auto previous=updates;
 require(saomd::refreshOwnedFooter(true,root,denied,find,visible,touch)==0&&updates==previous);
 printf("PASS: %u owned Footer UI, denied gates, missing nodes and formation-preservation checks.\n",checks);
}
