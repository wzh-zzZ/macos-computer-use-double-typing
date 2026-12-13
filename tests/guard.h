#import "../src/GuardPolicy.h"

// No global event tap or simulated keypress. The callback receives an inert local object.
static void guardTests(void) {
    unsigned n = 0;
#define VERIFY(...) do { assert((__VA_ARGS__)); n++; } while(0)
    NSSet *a = [NSSet setWithArray:@[@1,@2]];
    NSSet *b = [NSSet setWithArray:@[@3,@4]];
    NSSet *one = [NSSet setWithObject:@5];
    Snapshot s = @{@42:@{@17:a,@18:b,@19:one}};
    Routes routes = candidates(s,NO,99);
    VERIFY(!candidates(nil,NO,99));
    VERIFY(!candidates(@{},YES,99).count);
    VERIFY(routes.count == 2);
    VERIFY([routes[@17] isEqual:@[@42,a]]);
    VERIFY([routes[@18] isEqual:@[@42,b]]);
    VERIFY(!routes[@19]);
    VERIFY(candidates(s,YES,99).count == 3);
    VERIFY(!candidates(s,YES,17)[@17]);
    VERIFY(!candidates(s,YES,42).count);
    VERIFY(!candidates(@{@42:@{@42:a}},NO,99).count);
    VERIFY(!candidates(@{@1:@{@10:a}},NO,99).count);
    VERIFY(!candidates(@{@42:@{@0:a,@1:b}},NO,99).count);
    VERIFY(!candidates(@{@42:@{@10:one,@11:one}},NO,99).count);
    VERIFY(!candidates(@{@42:@{@10:one},@43:@{@10:one}},YES,99).count);
    VERIFY(!candidates(@{@42:@{@10:a},@43:@{@10:one}},NO,99).count);
    Routes several = candidates(@{@42:@{@10:a,@20:b},@43:@{@10:b,@30:a}},NO,99);
    VERIFY(several.count == 2 && !several[@10]);
    VERIFY([several[@20][0] isEqual:@42]);
    VERIFY([several[@30][0] isEqual:@43]);
    VERIFY(![routes[@17] isEqual:candidates(@{@42:@{@17:b}},NO,99)[@17]]);
    VERIFY(![routes[@17] isEqual:candidates(@{@43:@{@17:a}},NO,99)[@17]]);
    VERIFY(decide(0,1,0,1,1,3)==Drop);
    VERIFY(decide(1,0,0,1,1,3)==Drop);
    VERIFY(decide(1,1,0,0,0,1)==Observe);
    VERIFY(decide(1,1,0,0,0,2)==Observe);
    VERIFY(decide(1,1,0,0,0,3)==Connect);
    VERIFY(decide(1,1,0,1,1,3)==Keep);
    VERIFY(decide(1,1,0,1,0,3)==Block);
    VERIFY(decide(1,1,1,0,0,3)==Block);
    BOOL disabled = NO;
    CGEventRef event = CGEventCreate(NULL);
    assert(event);
    VERIFY(passThrough(NULL,kCGEventKeyDown,event,&disabled)==event && !disabled);
    VERIFY(passThrough(NULL,kCGEventKeyUp,event,&disabled)==event && !disabled);
    VERIFY(passThrough(NULL,kCGEventFlagsChanged,event,&disabled)==event && !disabled);
    VERIFY(!passThrough(NULL,kCGEventTapDisabledByTimeout,NULL,&disabled) && disabled);
    disabled = NO;
    VERIFY(!passThrough(NULL,kCGEventTapDisabledByUserInput,NULL,&disabled) && disabled);
    CFRelease(event);
    printf("PASS: %u multi-app, lifecycle and pass-through checks\n",n);
#undef VERIFY
}
