#pragma once
#import "Policy.h"

// A single, transient comparison record. No character translation or event history.
typedef struct {
    uint64_t timestamp, flags;
    int64_t code, keyboard, source, state, target, tag;
    bool down, autorepeat;
} Stamp;

typedef struct {
    Stamp last;
    uint64_t arrived;
} Comparator;

static inline BOOL exactCopy(Comparator *state, Stamp e, pid_t target, uint64_t now) {
    Stamp prior = state->last;
    uint64_t previous = state->arrived;
    *state = (Comparator){0};
    if (target <= 1 || e.target != target || !e.down || !e.timestamp || e.autorepeat ||
        e.source != 0 || e.state != kCGEventSourceStateHIDSystemState || e.tag ||
        e.code < 0 || e.code > 127 || !now) return NO;
    if (previous && now >= previous && now - previous <= 20000000ULL &&
        e.timestamp == prior.timestamp && e.code == prior.code &&
        e.flags == prior.flags && e.keyboard == prior.keyboard && prior.target == e.target)
        return YES;
    *state = (Comparator){e, now};
    return NO;
}

// Only enable for the chosen process. Do not combine taps from separate helpers.
static inline NSNumber *guardOwner(Snapshot state, pid_t target) {
    if (target <= 1 || state.count != 1) return nil;
    NSNumber *owner = state.allKeys.firstObject;
    if (owner.intValue <= 1 || owner.intValue == target) return nil;
    return state[owner][@(target)].count >= 2 ? owner : nil;
}
