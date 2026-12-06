#include "../native/CoopSearchDelivery.hpp"
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace saomd;
static unsigned checks,calls,failures;static int a,b;static bool empty=false,malformed=false;
static void require(bool ok){if(!ok)std::abort();++checks;}
template<class F>void reject(F f){bool failed=false;try{f();}catch(...){failed=true;}require(failed);}
static void parser(void *p,void *,const NativeValueMap *,const std::int32_t *code){
 require(*code==0);std::vector<void *> rows;if(!empty)rows={&a,&b};
 static_cast<CoopSearchHTTPClosure *>(p)->completion(malformed?nullptr:&rows,!malformed);
}
int main(){
 auto all=originalCoopSearchSelection("quest-board/party/search");require(!all.quest&&!all.event);
 auto event=originalCoopSearchSelection("quest-board/party/search?master_event_id=4202");require(event.event==4202&&!event.quest);
 auto quest=originalCoopSearchSelection("quest-board/party/search?quest_key=4202021&master_event_id=4202");require(quest.quest==4202021&&quest.event==4202);
 auto friends=originalCoopSearchSelection("quest-board/party/friend");require(friends.friendsOnly&&!friends.guildOnly&&!friends.quest);
 auto guild=originalCoopSearchSelection("quest-board/party/guild");require(guild.guildOnly&&!guild.friendsOnly&&!guild.quest);
 for(const char *uri:{"team-pvp/search","quest-board/party/search?", "quest-board/party/search?quest_key=-1",
  "quest-board/party/search?quest_key=1&quest_key=2","quest-board/party/search?master_event_id=0","quest-board/party/search?quest_key=2147483648",
  "quest-board/party/search?quest_key=1&", "quest-board/party/search?token=1"})reject([&]{originalCoopSearchSelection(uri);});
 NativeValueMap body{{"data",NativeValue::vector({})}};std::vector<void *> copied;
 CoopSearchReply callback=[&](std::vector<void *> *rows,bool ok){if(!ok){require(!rows);++failures;return;}require(rows!=nullptr);copied=*rows;++calls;};
 auto target=*reinterpret_cast<void **>(reinterpret_cast<unsigned char *>(&callback)+24);auto table=*static_cast<void **>(target);
 auto first=std::make_unique<CoopSearchDelivery>(&callback,table),none=std::make_unique<CoopSearchDelivery>(&callback,table),bad=std::make_unique<CoopSearchDelivery>(&callback,table),stale=std::make_unique<CoopSearchDelivery>(&callback,table);
 callback=nullptr;
 reject([&]{first->deliver({},parser);});require(calls==0);
 require(first->deliver(body,parser)&&calls==1&&copied==std::vector<void *>({&a,&b}));
 require(first->transferred()&&!first->fail(true));reject([&]{first->deliver(body,parser);});
 empty=true;require(none->deliver(body,parser)&&calls==2&&copied.empty());
 malformed=true;require(!bad->deliver(body,parser)&&failures==1&&!bad->fail(true));
 require(!stale->fail(false)&&!stale->fail(true)&&failures==1);
 printf("PASS: %u original search route, borrowed-vector ownership, empty-list and stale response assertions.\n",checks);
}
