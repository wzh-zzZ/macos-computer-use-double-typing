#pragma once
#import "Snapshot.h"
#import "GuardPolicy.h"

// All lifecycle operations and callbacks run on the main run loop.
@interface Route : NSObject {
    CFMachPortRef port;
    CFRunLoopSourceRef source;
    BOOL disabled;
}
@property(nonatomic) NSRunningApplication *app;
@property(nonatomic) NSArray *identity;
@property(nonatomic) unsigned samples;
@property(nonatomic) BOOL failed;
- (void)disconnect;
- (BOOL)connect;
- (BOOL)healthy;
@end

@implementation Route
- (void)disconnect {
    if (source) { CFRunLoopSourceInvalidate(source); CFRelease(source); source = NULL; }
    if (port) { CFMachPortInvalidate(port); CFRelease(port); port = NULL; }
}
- (void)dealloc { [self disconnect]; }
- (BOOL)connect {
    pid_t pid = self.app.processIdentifier;
    if (pid <= 1 || self.app.terminated || !isHelper([self.identity[0] intValue])) return NO;
    CGEventMask keys = CGEventMaskBit(kCGEventKeyDown) | CGEventMaskBit(kCGEventKeyUp)
                     | CGEventMaskBit(kCGEventFlagsChanged);
    port = CGEventTapCreateForPid(pid, kCGHeadInsertEventTap, kCGEventTapOptionDefault,
                                   keys, passThrough, &disabled);
    if (port) source = CFMachPortCreateRunLoopSource(NULL, port, 0);
    if (!source) return NO;
    CFRunLoopAddSource(CFRunLoopGetMain(), source, kCFRunLoopCommonModes);
    NSMutableSet *own = [NSMutableSet set];
    Routes check = candidates(snapshotWithOwn(own), YES, getpid());
    return !self.app.terminated && [self.identity isEqual:check[@(pid)]] &&
           [own containsObject:@(pid)] && self.healthy;
}
- (BOOL)healthy { return port && !disabled && CGEventTapIsEnabled(port); }
- (BOOL)connected { return port != NULL; }
@end

@interface Engine : NSObject
@property(nonatomic) NSMutableDictionary<NSNumber *, Route *> *routes;
@property(nonatomic) BOOL scanFailed;
- (void)clear;
- (void)scan:(BOOL)singles;
@end

@implementation Engine
- (instancetype)init {
    if ((self = [super init])) _routes = [NSMutableDictionary dictionary];
    return self;
}
- (void)clear {
    for (Route *route in self.routes.allValues) [route disconnect];
    [self.routes removeAllObjects];
    self.scanFailed = NO;
}
- (void)scan:(BOOL)singles {
    NSMutableSet *own = [NSMutableSet set];
    Routes desired = candidates(snapshotWithOwn(own), singles, getpid());
    self.scanFailed = !desired;
    for (NSNumber *pid in self.routes.allKeys) {
        Route *r = self.routes[pid];
        if (r.app.terminated || ![r.identity isEqual:desired[pid]]) {
            [r disconnect];
            [self.routes removeObjectForKey:pid];
        }
    }
    for (NSNumber *pid in desired) {
        Route *r = self.routes[pid];
        if (!r) {
            NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid.intValue];
            if (!app || app.terminated || !app.bundleIdentifier.length ||
                app.activationPolicy == NSApplicationActivationPolicyProhibited) continue;
            r = [Route new];
            r.app = app;
            r.identity = desired[pid];
            self.routes[pid] = r;
        }
        if (r.samples < 3) ++r.samples;
        RouteStep step = decide([r.identity isEqual:desired[pid]], !r.app.terminated,
                                r.failed, r.connected, r.healthy && [own containsObject:pid], r.samples);
        if (step == Drop) {
            [r disconnect];
            [self.routes removeObjectForKey:pid];
        } else if (step == Block || (step == Connect && ![r connect])) {
            [r disconnect];
            r.failed = YES; // Retrying requires a user action or a new registration.
        }
    }
}
@end
