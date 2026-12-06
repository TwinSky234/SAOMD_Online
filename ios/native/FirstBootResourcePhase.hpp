#pragma once

namespace saomd {
enum class ResourcePhase { full, intro, tutorial, postScout };

inline ResourcePhase linkStartResourcePhase(bool mainReady, bool repairing, bool verifiedStarterPlan,
                                            bool freshEnrollment, bool scoutComplete, bool introPending) {
    if (mainReady || repairing) return ResourcePhase::full;
    if (verifiedStarterPlan && freshEnrollment)
        return scoutComplete ? ResourcePhase::full : ResourcePhase::tutorial;
    return introPending ? ResourcePhase::intro : ResourcePhase::full;
}

inline bool postScoutDownloadPending(bool starterReady, bool ownerMatches, bool scoutComplete,
                                     bool stableTown, bool resourceGateBusy) {
    return starterReady && ownerMatches && scoutComplete && stableTown && !resourceGateBusy;
}

inline bool firstBootBulkBoundaryReached(unsigned initializePhase, bool verifiedStarterReady) {
    // InitializeScene enters the original asset download at phase 20.
    // The offline path jumps from 14 directly to 26, before entering the tutorial.
    return initializePhase >= (verifiedStarterReady ? 20u : 14u);
}
}
