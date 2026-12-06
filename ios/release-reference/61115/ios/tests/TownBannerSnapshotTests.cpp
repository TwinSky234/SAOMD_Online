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
 std::vector<saomd::TownBannerRecord> verified{{10,2,{0,0,0},1900000000},{15,2,{0,0,0},1900000100}};
 auto returnToTown=saomd::activeTownBannerCache(verified,1800000000);
 assert(returnToTown.size()==2); // Retained despite a new empty native input.
 std::vector<void *> rows;for(auto &row:returnToTown)rows.push_back(&row);
 auto rebuilt=pool.copy(rows);assert(rebuilt==widget);
 returnToTown.clear();assert(static_cast<saomd::TownBannerRecord *>(rebuilt[0])->id==10);
 assert(saomd::activeTownBannerCache(verified,1900000000).size()==1);
 assert(saomd::activeTownBannerCache(verified,1900000100).empty());
 assert(saomd::activeTownBannerCache({},1800000000).empty()); // Removed schedule stays empty.
 for(auto bad:std::vector<std::vector<void *>>{{nullptr},std::vector<void *>(17,&replacement)}){
  bool rejected=false;try{pool.copy(bad);}catch(...){rejected=true;}assert(rejected);
 }
 std::cout<<"PASS: immutable Town records survive refresh; no account data involved.\n";
}
