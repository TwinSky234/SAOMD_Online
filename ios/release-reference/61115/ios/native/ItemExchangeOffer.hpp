#pragma once

#import <Foundation/Foundation.h>

namespace saomd {
struct ItemExchangeOffer {
 int quantity;
 int cost;
 int rewardGroup;
 int costGroup;
 bool monthly;
};

inline ItemExchangeOffer itemExchangeOffer(id identity) {
 if (![identity isKindOfClass:NSNumber.class]) return {};
 const NSInteger item = [identity integerValue];
 if (![identity isEqual:@(item)]) return {};
 if (item >= 12001 && item <= 12007) return {10, 100, 910618 + int(item - 12001), 13002010, false};
 if (item == 12050) return {1, 1000, 910617, 13002100, true};
 if (item == 4001) return {1, 250, 9706801, 13002025, false};
 if (item == 5001) return {1, 250, 9706901, 13002025, false};
 return {};
}
}
