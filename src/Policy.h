#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

// helper PID -> application PID -> set of event tap IDs
typedef NSDictionary<NSNumber *, NSDictionary<NSNumber *, NSSet<NSNumber *> *> *> *Snapshot;
typedef Snapshot (^Scan)(void);
typedef BOOL (^HelperCheck)(pid_t);
typedef BOOL (^Confirm)(void);
typedef BOOL (^Stop)(pid_t);
typedef BOOL (^Verify)(pid_t);

typedef enum {
    NoMatch, Ambiguous, Cancelled, StateChanged, StopFailed, Unverified, Cleared, ScanFailed
} Outcome;

static inline BOOL keyboardTap(CGEventTapInformation tap) {
    CGEventMask keys = CGEventMaskBit(kCGEventKeyDown) | CGEventMaskBit(kCGEventKeyUp);
    return tap.enabled && !(tap.options & kCGEventTapOptionListenOnly)
        && tap.processBeingTapped > 1 && tap.tappingProcess > 1
        && (tap.eventsOfInterest & keys) == keys;
}

static inline BOOL repeated(Snapshot state) {
    for (NSDictionary *apps in state.allValues)
        for (NSSet *ids in apps.allValues)
            if (ids.count >= 2) return YES;
    return NO;
}

// Never rely on counts alone. Recheck the entire snapshot and executable after confirmation.
static inline Outcome recover(Snapshot before, Scan scan, HelperCheck helper,
                              Confirm confirm, Stop stop, Verify verify) {
    if (!before) return ScanFailed;
    if (!repeated(before)) return NoMatch;
    if (before.count != 1) return Ambiguous;
    pid_t pid = before.allKeys.firstObject.intValue;
    if (pid <= 1 || !helper(pid)) return StateChanged;
    if (!confirm()) return Cancelled;
    Snapshot after = scan();
    if (!after) return ScanFailed;
    if (![before isEqual:after] || !helper(pid)) return StateChanged;
    if (!stop(pid)) return StopFailed;
    return verify(pid) ? Cleared : Unverified;
}
