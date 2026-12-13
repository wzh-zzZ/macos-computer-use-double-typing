// Exercise the production engine with local, unused Mach ports. No keyboard tap is installed.
#import "../src/Snapshot.h"
@interface TestApplication : NSObject
@property pid_t processIdentifier;
@property BOOL terminated;
@property NSString *bundleIdentifier;
@property NSApplicationActivationPolicy activationPolicy;
@end
static NSMutableDictionary<NSNumber *, TestApplication *> *apps;
@implementation TestApplication
+ (instancetype)runningApplicationWithProcessIdentifier:(pid_t)pid { return apps[@(pid)]; }
@end

static Snapshot fixture;
static NSMutableSet *connectedPIDs;
static unsigned attempts;
static Snapshot readFixture(NSMutableSet *own) {
    [own unionSet:connectedPIDs];
    return fixture;
}
static void unused(CFMachPortRef port, void *msg, CFIndex size, void *info) {
    (void)port; (void)msg; (void)size; (void)info;
}
static CFMachPortRef mockPort(pid_t pid, CGEventTapPlacement placement, CGEventTapOptions options,
                              CGEventMask keys, CGEventTapCallBack callback, void *ctx) {
    assert(placement==kCGHeadInsertEventTap && options==kCGEventTapOptionDefault);
    assert(keys==0x1c00 && callback==passThrough && ctx);
    ++attempts;
    if (pid==13) return NULL;
    [connectedPIDs addObject:@(pid)];
    return CFMachPortCreate(NULL,unused,NULL,NULL);
}
#define NSRunningApplication TestApplication
#define CGEventTapCreateForPid mockPort
#define CGEventTapIsEnabled CFMachPortIsValid
#define snapshotWithOwn readFixture
#define isHelper(pid) ((pid)==42)
#import "../src/Engine.h"
#undef isHelper
#undef snapshotWithOwn
#undef CGEventTapIsEnabled
#undef CGEventTapCreateForPid
#undef NSRunningApplication

static void engineTests(void) {
    Engine *engine = [Engine new];
    connectedPIDs = [NSMutableSet set];
    apps = [NSMutableDictionary dictionary];
    for (int i=11;i<=14;i++) {
        TestApplication *app = [TestApplication new];
        app.processIdentifier = i;
        app.bundleIdentifier = @"test.app";
        apps[@(i)] = app;
    }
    NSSet *a = [NSSet setWithArray:@[@1,@2]], *b = [NSSet setWithArray:@[@3,@4]];
    NSSet *c = [NSSet setWithArray:@[@5,@6]], *one = [NSSet setWithObject:@7];
    fixture = @{@42:@{@11:a,@12:b,@13:c,@14:one}};
    [engine scan:NO]; [engine scan:NO];
    assert(!attempts && engine.routes.count==3);
    [engine scan:NO];
    assert(attempts==3 && engine.routes[@13].failed);
    assert(engine.routes[@11].connected && engine.routes[@12].connected);
    Route *first = engine.routes[@11], *second = engine.routes[@12];
    for (int i=0;i<200;i++) [engine scan:NO];
    assert(attempts==3 && !engine.routes[@14]);
    fixture = @{@42:@{@11:[NSSet setWithArray:@[@8,@9]],@12:b,@13:c,@14:one}};
    [engine scan:YES];
    assert(!first.connected && second.connected && attempts==3);
    [engine scan:YES]; [engine scan:YES];
    assert(attempts==5 && engine.routes[@14].connected);
    [engine scan:NO];
    assert(!engine.routes[@14] && second.connected);
    [connectedPIDs removeObject:@12];
    [engine scan:NO];
    assert(second.failed && !second.connected && engine.routes[@11].connected);
    fixture = nil;
    [engine scan:NO];
    assert(engine.scanFailed && !engine.routes.count);
    fixture = @{@42:@{@11:a}};
    [engine scan:NO]; [engine scan:NO]; [engine scan:NO];
    Route *last = engine.routes[@11];
    assert(last.connected && !engine.scanFailed);
    [engine clear];
    assert(!last.connected && !engine.routes.count);
    puts("PASS: 11 engine checks with concurrent targets and a simulated access denial");
}
