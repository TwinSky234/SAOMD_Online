#pragma once
#import <Foundation/Foundation.h>
#include <cstdint>

namespace saomd {
struct ScoutDisplaySchedule {
 std::int32_t opens=0;
 std::int32_t closes=INT32_MAX;
 bool scheduled=false;
};

inline bool scoutScheduleSecond(id value,std::int32_t minimum){
 return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()&&
  [value doubleValue]>=minimum&&[value doubleValue]<=INT32_MAX&&[value doubleValue]==[value longLongValue];
}

inline NSNumber *scoutEventScheduleSecond(id value){
 if(scoutScheduleSecond(value,1))return value;
 if(![value isKindOfClass:NSString.class]||[value length]>64)return nil;
 NSISO8601DateFormatter *formatter=[NSISO8601DateFormatter new];
 formatter.formatOptions=NSISO8601DateFormatWithInternetDateTime|NSISO8601DateFormatWithFractionalSeconds;
 NSDate *date=[formatter dateFromString:value];
 if(!date){
  formatter.formatOptions=NSISO8601DateFormatWithInternetDateTime;
  date=[formatter dateFromString:value];
 }
 const auto seconds=date.timeIntervalSince1970;
 return seconds>=1&&seconds<=INT32_MAX?@(static_cast<std::int32_t>(seconds)):nil;
}

inline ScoutDisplaySchedule scoutDisplaySchedule(NSDictionary *banner){
 const bool weapon=banner[@"groups"]!=nil;
 const bool event=banner[@"medal_id"]!=nil||banner[@"item_id"]!=nil;
 if(weapon&&[banner[@"clientId"]isEqual:@555101])return {};
 id start=banner[@"startsAt"],end=banner[@"endsAt"];
 if(weapon&&!start&&!end&&[banner[@"townPromo"]isKindOfClass:NSDictionary.class]){
  NSDictionary *promo=banner[@"townPromo"];
  start=promo[@"starts_at"];
  end=promo[@"ends_at"];
 }
 if(event&&!start&&!end){
  id opening=banner[@"starts_at"];
  start=!opening||opening==NSNull.null?@0:scoutEventScheduleSecond(opening);
  end=scoutEventScheduleSecond(banner[@"expires_at"]?:banner[@"ends_at"]);
 }else if(event&&!start){
  // Older Event Scout quotes carry only a closing time.
  start=@0;
 }
 if(!scoutScheduleSecond(start,event?0:1)||!scoutScheduleSecond(end,1)||[end intValue]<=[start intValue])return {};
 return {[start intValue],[end intValue],true};
}
}
