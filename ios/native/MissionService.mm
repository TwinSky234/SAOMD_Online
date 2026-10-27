// Backend/native integration unit. Not installed into driver dispatch until the
// complete account/thread/scene compatibility gate is enabled for the bulk IPA.
#import "../backend/SAOBackendClient.h"
#include "MissionDelivery.hpp"
#include "MenuRequestContext.hpp"
#include <cmath>

static std::int32_t integerField(NSDictionary *row, NSString *key, std::int32_t minimum) {
  id v = row[key];
  if (![v isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)v) == CFBooleanGetTypeID() ||
      [v doubleValue] < minimum || [v doubleValue] > INT32_MAX || [v doubleValue] != [v longLongValue])
    throw std::invalid_argument("Invalid mission integer");
  return [v intValue];
}
static std::vector<saomd::MissionRow> missionRows(id input) {
  if (![input isKindOfClass:NSArray.class] || [input count] > 512)
    throw std::invalid_argument("Invalid mission array");
  std::vector<saomd::MissionRow> rows;
  for (id row in input) {
    if (![row isKindOfClass:NSDictionary.class] || ![row[@"is_guild"] isEqual:@NO])
      throw std::invalid_argument("Unsupported mission record");
    auto masterID = integerField(row, @"id", 1);
    rows.push_back({static_cast<std::uint32_t>(masterID), integerField(row,@"status",0),
                   integerField(row,@"progress",0), integerField(row,@"current_value",0),
                   integerField(row,@"target_value",1), integerField(row,@"expire_date",-1)});
  }
  return rows;
}
extern "C" bool sao_request_original_mission_list(SAOBackendClient *client, const void *container, std::uintptr_t image) noexcept {
  if (!client || !container || !NSThread.isMainThread || !image) return false;
  try {
    auto callback = std::make_shared<saomd::MissionDelivery>(container,
      reinterpret_cast<void *>(image + 0x11bb128), reinterpret_cast<saomd::MissionSetter>(image + 0x191ab8));
    auto api=reinterpret_cast<void *(*)()>(image+0x3fbe0c)();
    auto current=SAOMenuRequestContext(client,image,api);if(!current)return false;
    [client readMissionListWithCompletion:^(NSDictionary *reply, NSError *error) {
      try {
        if (!current() || error || ![reply[@"challenge"] isKindOfClass:NSArray.class] || [reply[@"challenge"] count] ||
            ![reply[@"guild"] isKindOfClass:NSArray.class] || [reply[@"guild"] count]) {
          callback->fail(); return;
        }
        callback->deliver(missionRows(reply[@"normal"]), missionRows(reply[@"daily"]));
      } catch (...) { callback->fail(); }
    }];
    return true;
  } catch (...) { return false; }
}
