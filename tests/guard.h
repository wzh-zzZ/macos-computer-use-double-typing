#import "../src/GuardPolicy.h"

// Simulates metadata only. No event tap, window or Accessibility permission required.
static void guardTests(void) {
    Stamp a = {.timestamp=100, .keyboard=1, .target=17, .state=1, .code=26, .down=true};
    Comparator c = {0};
    int count = 0;
    assert(!exactCopy(&c,a,17,100)); ++count;
    assert(exactCopy(&c,a,17,101)); ++count;
    assert(!exactCopy(&c,a,17,102)); ++count;
    assert(!exactCopy(&c,a,17,20000103)); ++count;
#define PASS_CHANGE(field, value) do { \
    Comparator state = {0}; Stamp other = a; other.field = (value); \
    assert(!exactCopy(&state,a,17,100)); assert(!exactCopy(&state,other,17,101)); ++count; \
} while (0)
    PASS_CHANGE(timestamp,101);
    PASS_CHANGE(timestamp,0);
    PASS_CHANGE(target,18);
    PASS_CHANGE(down,false);
    PASS_CHANGE(code,51);
    PASS_CHANGE(code,123);
    PASS_CHANGE(code,36);
    PASS_CHANGE(code,-1);
    PASS_CHANGE(code,128);
    PASS_CHANGE(flags,1);
    PASS_CHANGE(keyboard,2);
    PASS_CHANGE(autorepeat,true);
    PASS_CHANGE(tag,1);
    PASS_CHANGE(source,42);
    PASS_CHANGE(state,0);
#undef PASS_CHANGE
    Stamp keyUp = a; keyUp.down = false;
    assert(!exactCopy(&c,keyUp,17,20000104));
    assert(!exactCopy(&c,a,17,20000105)); ++count;
    for (int i=0; i<10000; ++i) {
        ++a.timestamp;
        assert(!exactCopy(&c,a,17,20000106+i));
    }
    ++count;
    NSSet *two = [NSSet setWithArray:@[@1,@2]];
    NSSet *one = [NSSet setWithObject:@1];
    Snapshot s = @{@42:@{@17:two}};
    assert([guardOwner(s,17) isEqual:@42]); ++count;
    assert(!guardOwner(s,18)); ++count;
    assert(!guardOwner(nil,17)); ++count;
    assert(!guardOwner(@{@42:@{@17:one,@18:one}},17)); ++count;
    assert(!guardOwner(@{@42:@{@17:two},@43:@{@18:one}},17)); ++count;
    assert(!guardOwner(@{@42:@{@42:two}},42)); ++count;
    printf("PASS: %d guard cases including a 10,000-event distinct sequence\n",count);
}
