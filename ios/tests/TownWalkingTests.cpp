#include "../native/TownWalking.hpp"
#include "../native/TownSeason.hpp"
#include <cassert>
#include <cstdio>
#include <limits>

using saomd::TownShortcut;
using saomd::TownWalking;
using saomd::TownWalkPoint;

int main() {
 static_assert(saomd::townUsesLandmarkLayout(saomd::defaultTownBackground));
 static_assert(saomd::townSeasonBackground(4) == 102301);
 static_assert(saomd::townSeasonBackground(7) == 100601);
 static_assert(saomd::townSeasonBackground(10) == 101301);
 static_assert(saomd::townSeasonBackground(12) == 100901);
 static_assert(saomd::townSeasonBackground(11) == 0);
 static_assert(!saomd::townUsesLandmarkLayout(0));
 static_assert(!saomd::townUsesLandmarkLayout(0xFFFFFFFF));
 for(unsigned month = 1; month <= 12; ++month) {
  const auto background = saomd::townSeasonBackground(month);
  if(background) assert(saomd::townUsesLandmarkLayout(background));
 }
 TownWalking walking;
 assert(walking.observe({.98f,.5f}) == TownShortcut::none);
 assert(walking.observe({.98f,.5f}) == TownShortcut::none);
 assert(walking.observe({.92f,.5f}) == TownShortcut::none);
 assert(walking.observe({.97f,.5f}) == TownShortcut::quest);
 assert(walking.observe({.99f,.5f}) == TownShortcut::none);

 auto approach=[&](TownWalkPoint from,TownWalkPoint to,TownShortcut destination) {
  walking.reset();
  assert(walking.observe(from) == TownShortcut::none);
  assert(walking.observe(to) == destination);
  assert(walking.observe(to) == TownShortcut::none);
 };
 approach({.10f,.6f},{.035f,.6f},TownShortcut::scout);
 approach({.50f,.25f},{.50f,.15f},TownShortcut::multi);
 approach({.33f,.25f},{.33f,.15f},TownShortcut::shop);
 approach({.68f,.25f},{.68f,.15f},TownShortcut::exchange);
 approach({.24f,.5f},{.34f,.5f},TownShortcut::none);
 approach({.50f,.5f},{.02f,.5f},TownShortcut::none);
 approach({.91f,.5f},{std::numeric_limits<float>::quiet_NaN(),.5f},TownShortcut::none);
 assert(walking.observe({.99f,.5f}) == TownShortcut::none);
 const auto left=saomd::townWalkPoint(85,50,100,20,1000,100,.3f);
 const auto right=saomd::townWalkPoint(1055,50,100,20,1000,100,.3f);
 assert(left.street==0&&right.street==1);
 approach({.94f,.3f},right,TownShortcut::quest);
 approach({.08f,.3f},left,TownShortcut::scout);
 std::puts("PASS: Town walking enters a destination once and ignores spawn and teleport.");
}
