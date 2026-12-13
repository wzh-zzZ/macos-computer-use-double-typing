// Policy-only tests. This translation unit does not include the real signal sender.
#import "../src/Policy.h"
#import <assert.h>
#import "guard.h"
#import "engine.h"

static int cases;
static Snapshot pair(void) { return @{@42:@{@17:[NSSet setWithArray:@[@1,@2]]}}; }
static void check(Snapshot before, Snapshot after, BOOL agree, int invalidAt,
                  BOOL sent, BOOL verified, Outcome expected, int expectedCalls) {
    __block int calls = 0, checks = 0, prompts = 0;
    Outcome result = recover(before, ^{ return after; },
        ^BOOL(pid_t pid) { assert(pid == 42); return ++checks != invalidAt; },
        ^BOOL{ ++prompts; return agree; },
        ^BOOL(pid_t pid) { assert(pid == 42); ++calls; return sent; },
        ^BOOL(pid_t pid) { assert(pid == 42 && calls == 1); return verified; });
    assert(result == expected && calls == expectedCalls);
    if (expected == NoMatch || expected == Ambiguous || !before) assert(!prompts);
    ++cases;
}

int main(void) {
    @autoreleasepool {
        NSSet *one = [NSSet setWithObject:@1];
        check(nil,nil,YES,0,YES,YES,ScanFailed,0);
        check(@{},nil,YES,0,YES,YES,NoMatch,0);
        check(@{@42:@{@17:one}},nil,YES,0,YES,YES,NoMatch,0);
        check(@{@42:@{@17:one,@18:one}},nil,YES,0,YES,YES,NoMatch,0);
        check(@{@42:pair()[@42],@43:@{@19:one}},nil,YES,0,YES,YES,Ambiguous,0);
        check(pair(),nil,NO,0,YES,YES,Cancelled,0);
        check(pair(),nil,YES,0,YES,YES,ScanFailed,0);
        check(pair(),@{},YES,0,YES,YES,StateChanged,0);
        check(pair(),@{@42:@{@17:[NSSet setWithArray:@[@1,@3]]}},YES,0,YES,YES,StateChanged,0);
        check(pair(),pair(),YES,1,YES,YES,StateChanged,0);
        check(pair(),pair(),YES,2,YES,YES,StateChanged,0);
        check(pair(),pair(),YES,0,NO,YES,StopFailed,1);
        check(pair(),pair(),YES,0,YES,NO,Unverified,1);
        check(pair(),pair(),YES,0,YES,YES,Cleared,1);
        CGEventTapInformation t = {0};
        t.enabled = true; t.processBeingTapped = 17; t.tappingProcess = 42;
        t.eventsOfInterest = 0x1c00;
        assert(keyboardTap(t));
        t.options = kCGEventTapOptionListenOnly; assert(!keyboardTap(t));
        t.options = 0; t.eventsOfInterest = 0x182000; assert(!keyboardTap(t));
        t.eventsOfInterest = 0x1c00; t.enabled = false; assert(!keyboardTap(t));
        t.enabled = true; t.processBeingTapped = 0; assert(!keyboardTap(t));
        printf("PASS: %d recovery cases and 5 event tap checks\n", cases);
        guardTests();
        engineTests();
    }
}
