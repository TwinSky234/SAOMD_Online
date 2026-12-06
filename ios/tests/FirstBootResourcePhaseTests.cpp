#include "../native/FirstBootResourcePhase.hpp"
#include <cassert>

int main() {
    using namespace saomd;
    assert(linkStartResourcePhase(false, false, true, true, false, true) == ResourcePhase::tutorial);
    assert(linkStartResourcePhase(false, false, true, true, false, false) == ResourcePhase::tutorial);
    assert(linkStartResourcePhase(false, false, true, true, true, true) == ResourcePhase::full);
    assert(linkStartResourcePhase(true, false, true, true, false, true) == ResourcePhase::full);
    assert(linkStartResourcePhase(false, true, true, true, false, true) == ResourcePhase::full);
    assert(linkStartResourcePhase(false, false, true, false, false, false) == ResourcePhase::full);
    assert(linkStartResourcePhase(false, false, false, true, false, true) == ResourcePhase::intro);
    assert(linkStartResourcePhase(false, false, false, false, false, false) == ResourcePhase::full);

    assert(postScoutDownloadPending(true, true, true, true, false));
    assert(!postScoutDownloadPending(true, false, true, true, false));
    assert(!postScoutDownloadPending(true, true, false, true, false));
    assert(!postScoutDownloadPending(true, true, true, false, false));
    assert(!postScoutDownloadPending(true, true, true, true, true));
    assert(!postScoutDownloadPending(false, true, true, true, false));

    assert(!firstBootBulkBoundaryReached(13, false));
    assert(firstBootBulkBoundaryReached(14, false));
    assert(!firstBootBulkBoundaryReached(14, true));
    assert(!firstBootBulkBoundaryReached(19, true));
    assert(firstBootBulkBoundaryReached(20, true));
    assert(firstBootBulkBoundaryReached(26, true));
}
