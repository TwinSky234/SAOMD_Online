#include "../native/TownBannerSnapshot.hpp"
#ifdef NDEBUG
#undef NDEBUG
#endif
#include <cassert>
#include <iostream>
int main(){
 saomd::TownBannerSnapshots pool;
 auto first=std::make_unique<saomd::TownBannerRecord>(saomd::TownBannerRecord{10,2,{0,0,0},1900000000});
 auto second=std::make_unique<saomd::TownBannerRecord>(saomd::TownBannerRecord{15,2,{0,0,0},1900000100});
 std::vector<void *> original{first.get(),second.get()};auto widget=pool.copy(original);
 assert(widget.size()==2&&widget[0]!=first.get()&&widget[1]!=second.get());
 assert(pool.copy(original)==widget&&pool.size()==2);
 // Model the original refresh deleting its records while the old widget lives.
 original.clear();first.reset();second.reset();
 assert(static_cast<saomd::TownBannerRecord *>(widget[0])->id==10);
 assert(static_cast<saomd::TownBannerRecord *>(widget[1])->closedAt==1900000100);
 saomd::TownBannerRecord replacement{10,2,{0,0,0},1900000200};
 auto updated=pool.copy({&replacement});assert(updated[0]!=widget[0]&&pool.size()==3);
 assert(static_cast<saomd::TownBannerRecord *>(widget[0])->closedAt==1900000000);
 assert(pool.copy({}).empty());
 for(auto bad:std::vector<std::vector<void *>>{{nullptr},std::vector<void *>(17,&replacement)}){
  bool rejected=false;try{pool.copy(bad);}catch(...){rejected=true;}assert(rejected);
 }
 std::cout<<"PASS: immutable Town records survive refresh; no account data involved.\n";
}
