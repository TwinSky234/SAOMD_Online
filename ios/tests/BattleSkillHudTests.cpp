#include "../native/BattleSkillHud.hpp"
#include <cassert>
#include <cstdio>

using saomd::BattleHudPoint;
using saomd::orderBattleSkillHud;
using saomd::scoutRead;

template<class T> void put(void *data,std::size_t offset,T value){
 std::memcpy(static_cast<unsigned char *>(data)+offset,&value,sizeof(value));
}

struct Node {
 std::array<unsigned char,0x1a8> native{};
 BattleHudPoint position{};
 static const BattleHudPoint &get(void *p){return static_cast<Node *>(p)->position;}
 static void set(void *p,const BattleHudPoint &value){static_cast<Node *>(p)->position=value;}
};

struct Hud {
 std::array<unsigned char,0xb0> methods{};
 std::array<unsigned char,0x390> widget{};
 std::array<Node,3> buttons,locks,labels;
 Node panel;
 std::array<BattleHudPoint,3> lanes;

 explicit Hud(float side):lanes{{{side*-23,501},{side*10,377},{side*49,254}}}{
  put(methods.data(),0x98,&Node::set);
  put(methods.data(),0xa8,&Node::get);
  for(unsigned slot=0;slot<3;++slot){
   auto &button=buttons[slot],&lock=locks[slot],&label=labels[slot];
   for(auto node:{&button,&lock,&label})put(node->native.data(),0,methods.data());
   put(button.native.data(),0x1a0,&panel);
   put(lock.native.data(),0x1a0,&panel);
   put(label.native.data(),0x1a0,&button);
   button.position=lanes[slot];
   lock.position={button.position.x+0.5f,button.position.y-0.5f};
   label.position={318.5f,117.5f};
   put(widget.data(),0x2c0+8*slot,lanes[slot]);
   put(widget.data(),0x320+8*slot,&button);
   put(widget.data(),0x368+8*slot,&lock);
  }
 }

 void expect(std::array<unsigned,3> slots){
  for(unsigned lane=0;lane<3;++lane){
   const auto slot=slots[lane];
   auto p=lanes[lane],a=scoutRead<BattleHudPoint>(widget.data(),0x2c0+8*slot);
   assert(buttons[slot].position.x==p.x&&buttons[slot].position.y==p.y);
   assert(locks[slot].position.x==p.x+0.5f&&locks[slot].position.y==p.y-0.5f);
   assert(labels[slot].position.x==318.5f&&labels[slot].position.y==117.5f);
   assert(a.x==p.x&&a.y==p.y);
   assert(scoutRead<Node *>(widget.data(),0x320+8*slot)==&buttons[slot]);
  }
 }
};

int main(){
 for(float side:{1.f,-1.f}){
  Hud hud(side);
  auto widget=hud.widget.data();
  assert(orderBattleSkillHud(widget,{50,45,112}));
  hud.expect({1,0,2});
  assert(widget[0x380]==1);
  widget[0x380]=0;
  assert(!orderBattleSkillHud(widget,{50,45,112})&&widget[0x380]==0);
  assert(orderBattleSkillHud(widget,{112,UINT32_MAX,25}));
  hud.expect({2,0,1});
  assert(!orderBattleSkillHud(widget,{25,25,25}));
  assert(orderBattleSkillHud(widget,{20,40,60}));
  hud.expect({0,1,2});
  put(hud.locks[0].native.data(),0x1a0,&hud.buttons[0]);
  assert(!orderBattleSkillHud(widget,{50,45,112}));
  hud.expect({0,1,2});
 }
 std::puts("PASS: Leafa's 45/50/112 MP order, mirrored HUDs, character switches, and original button and overlay bindings.");
}
