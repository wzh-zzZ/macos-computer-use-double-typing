#pragma once
#import "GuardPolicy.h"

typedef NS_ENUM(int, GuardStep) { WaitForPair, ObservePair, AttachPort, KeepPort, EndSession };

// Reset the observation period on any change, including an ID-only replacement.
static inline GuardStep nextStep(BOOL targetAlive, BOOL expired, BOOL paused, BOOL active,
                                BOOL healthy, BOOL eligible, BOOL samePair, int samples) {
    if (!targetAlive || expired) return EndSession;
    if (paused || !eligible) return WaitForPair;
    if (!samePair) return ObservePair;
    if (active) return healthy ? KeepPort : EndSession;
    return samples >= 2 ? AttachPort : ObservePair;
}
