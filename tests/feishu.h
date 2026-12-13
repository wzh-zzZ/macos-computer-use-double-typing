#import "../src/FeishuPolicy.h"

static void feishuTests(void) {
    int count = 0;
#define STEP(alive,expired,paused,active,healthy,eligible,same,n,expected) do { \
    assert(nextStep(alive,expired,paused,active,healthy,eligible,same,n) == expected); ++count; \
} while (0)
    STEP(0,0,0,1,1,1,1,2,EndSession);
    STEP(1,1,0,1,1,1,1,2,EndSession);
    STEP(1,1,1,0,0,0,0,0,EndSession);
    STEP(1,0,1,1,1,1,1,2,WaitForPair);
    STEP(1,0,0,1,1,0,0,2,WaitForPair);
    STEP(1,0,0,0,0,0,0,0,WaitForPair);
    STEP(1,0,0,0,0,1,0,0,ObservePair);
    STEP(1,0,0,0,0,1,1,1,ObservePair);
    STEP(1,0,0,0,0,1,1,2,AttachPort);
    STEP(1,0,0,1,1,1,1,2,KeepPort);
    STEP(1,0,0,1,1,1,0,2,ObservePair);
    STEP(1,0,0,1,0,1,1,2,EndSession);
#undef STEP
    printf("PASS: %d Feishu session transitions\n", count);
}
