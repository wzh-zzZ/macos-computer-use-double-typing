#pragma once
#import "Policy.h"

// PID -> [helper PID, tap IDs]. Never combine IDs across processes or helpers.
typedef NSDictionary<NSNumber *, NSArray *> *Routes;
static inline Routes candidates(Snapshot state, BOOL singles, pid_t selfPID) {
    if (!state) return nil;
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    NSMutableSet *seen = [NSMutableSet set];
    for (NSNumber *helper in state) {
        for (NSNumber *pid in state[helper]) {
            if ([seen containsObject:pid]) {
                [result removeObjectForKey:pid];
                continue;
            }
            [seen addObject:pid];
            NSSet *ids = state[helper][pid];
            if (helper.intValue <= 1 || pid.intValue <= 1 || pid.intValue == selfPID ||
                helper.intValue == selfPID || state[pid] || ids.count < (singles ? 1U : 2U))
                continue;
            result[pid] = @[helper, [ids copy]];
        }
    }
    return result;
}

typedef NS_ENUM(int, RouteStep) { Drop, Observe, Connect, Keep, Block };
static inline RouteStep decide(BOOL current, BOOL alive, BOOL failed, BOOL attached,
                               BOOL healthy, unsigned samples) {
    if (!current || !alive) return Drop;
    if (failed || (attached && !healthy)) return Block;
    if (attached) return Keep;
    return samples >= 3 ? Connect : Observe;
}

// The callback never examines event fields or replaces, drops or posts events.
static inline CGEventRef passThrough(CGEventTapProxy proxy, CGEventType type,
                                     CGEventRef event, void *context) {
    (void)proxy;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput)
        *(BOOL *)context = YES;
    return event;
}
