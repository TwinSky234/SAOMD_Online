#include "../native/ScoutArtworkPlan.hpp"
#include <cassert>
#include <cstdio>
int main(){@autoreleasepool{
 assert([SAOScoutArtworkPlan(nil,true)isEqual:@[@"dream_stage_default.jpg"]]);
 NSDictionary *catalog=@{@"banners":@[@{@"art":@{@"key":@"event.png"}},@{@"art":@{@"key":@"event.png"}}]};
 assert(([SAOScoutArtworkPlan(catalog,false)isEqual:@[@"event.png",@"dream_stage_default.jpg"]]));
 NSMutableArray *rows=[NSMutableArray array];for(unsigned i=0;i<128;++i)[rows addObject:@{@"art":@{@"key":[NSString stringWithFormat:@"%u.png",i]}}];
 assert([SAOScoutArtworkPlan(@{@"banners":rows},false)count]==129);
 [rows addObject:rows[0]];bool failed=false;try{SAOScoutArtworkPlan(@{@"banners":rows},false);}catch(...){failed=true;}assert(failed);
 for(id value in @[@"../save.png",@"https://host/image.png",@"x.gif",@1]){
  failed=false;try{SAOScoutArtworkPlan(@{@"banners":@[@{@"art":@{@"key":value}}]},false);}catch(...){failed=true;}assert(failed);
 }
 puts("PASS: cold-cache Scout artwork plan isolates free equipment guide, deduplicates active art, bounds 128 banners plus default and rejects unsafe keys.");
}return 0;}
