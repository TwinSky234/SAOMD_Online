#pragma once

#include <cmath>

namespace saomd {
enum class TownShortcut { none, quest, scout, multi, shop, exchange };

struct TownWalkPoint {
 float street;
 float depth;
};

inline TownWalkPoint townWalkPoint(float x,float z,float left,float back,
    float width,float depth,float slope) {
 // Use the same horizontal projection and shortened right edge as the
 // original Town collision check.
 const float span=width-depth*slope;
 if(!(span>0&&depth>0)) return {NAN,NAN};
 return {(x+z*slope-left)/span,(z-back)/depth};
}

// Default Town layout. Depth runs from the back of the walkable street to
// the front. Only the exits cover the whole depth of the street.
inline TownShortcut townLandmark(TownWalkPoint point) {
 if(point.street >= .96f) return TownShortcut::quest;
 if(point.street <= .04f) return TownShortcut::scout;
 if(point.depth > .18f) return TownShortcut::none;
 if(point.street >= .46f && point.street <= .54f) return TownShortcut::multi;
 if(point.street >= .29f && point.street <= .36f) return TownShortcut::shop;
 if(point.street >= .64f && point.street <= .71f) return TownShortcut::exchange;
 return TownShortcut::none;
}

class TownWalking {
 TownWalkPoint previous{};
 bool sampled = false;
public:
 void reset() { sampled = false; }

 TownShortcut observe(TownWalkPoint point) {
  if(!std::isfinite(point.street) || !std::isfinite(point.depth) ||
     point.street < -.02f || point.street > 1.02f ||
     point.depth < -.02f || point.depth > 1.02f) {
   reset();
   return TownShortcut::none;
  }
  const auto destination = townLandmark(point);
  const auto distance = std::hypot(point.street - previous.street, point.depth - previous.depth);
  const bool entered = sampled && distance >= .001f && distance <= .18f &&
    townLandmark(previous) == TownShortcut::none;
  previous = point;
  sampled = true;
  return entered ? destination : TownShortcut::none;
 }
};
}
