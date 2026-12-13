#import "FeishuPolicy.h"

// Never inspect, modify, suppress or replay the event. Only note tap invalidation.
static CGEventRef passthrough(CGEventTapProxy proxy, CGEventType type, CGEventRef event, void *context) {
    (void)proxy;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput)
        *(BOOL *)context = YES;
    return event;
}

@interface FeishuSession : NSObject <NSApplicationDelegate> {
    NSRunningApplication *target;
    NSStatusItem *item;
    NSMenuItem *label, *pause, *remaining;
    NSTimer *timer;
    CFMachPortRef port;
    CFRunLoopSourceRef source;
    BOOL disabled, paused;
    NSNumber *owner;
    NSSet *pair;
    int samples;
    uint64_t deadline;
}
@end

@implementation FeishuSession
- (void)detach {
    if (source) { CFRunLoopSourceInvalidate(source); CFRelease(source); source = NULL; }
    if (port) { CFMachPortInvalidate(port); CFRelease(port); port = NULL; }
    owner = nil; pair = nil; samples = 0;
}
- (void)show:(NSString *)text symbol:(NSString *)symbol {
    if ([label.title isEqual:text]) return;
    label.title = text;
    item.button.toolTip = [@"Keyboard Guard · " stringByAppendingString:text];
    item.button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:text];
    if (!item.button.image) item.button.title = @"KG";
}
- (void)fail {
    [timer invalidate];
    [self detach];
    [NSApp activateIgnoringOtherApps:YES];
    report(L("飞书键盘保护已停止","Feishu protection stopped"),
           L("无法保持应用级连接。请检查 Keyboard Guard 是否仅获准访问飞书，然后重新打开。请勿授予整机控制权限。桌面控制服务仍在运行。",
             "The per-app connection is unavailable. Check access to Feishu only, then reopen Keyboard Guard. Do not grant full device access. The helper was left untouched."));
    [NSApp terminate:nil];
}
- (void)tick {
    uint64_t now = clock_gettime_nsec_np(CLOCK_MONOTONIC);
    unsigned minutes = (unsigned)((deadline - MIN(deadline,now) + 59999999999ULL)/60000000000ULL);
    remaining.title = [NSString stringWithFormat:L("将在 %u 分钟内退出","Exits within %u min"), minutes];
    pid_t pid = target.processIdentifier;
    Snapshot state = paused ? nil : snapshot();
    NSNumber *helper = guardOwner(state,pid);
    NSSet *ids = helper ? state[helper][@(pid)] : nil;
    BOOL same = [helper isEqual:owner] && [pair isEqual:ids];
    BOOL healthy = port && !disabled && CGEventTapIsEnabled(port) && hasKeyboardFilter(pid);
    switch (nextStep(!target.terminated, now >= deadline, paused, port != NULL, healthy,
                     helper != nil, same, samples)) {
        case EndSession:
            if (!target.terminated && now < deadline) [self fail];
            else [NSApp terminate:nil];
            return;
        case WaitForPair:
            [self detach];
            [self show:paused ? L("已暂停","Paused") :
                (state ? L("等待飞书控制记录","Waiting for Feishu control") :
                         L("检查失败，已断开","Scan failed, detached")) symbol:@"keyboard"];
            return;
        case ObservePair:
            if (!same) { [self detach]; owner = helper; pair = [ids copy]; }
            ++samples;
            [self show:L("正在核对飞书控制记录","Checking Feishu control") symbol:@"keyboard"];
            return;
        case KeepPort: return;
        case AttachPort: break;
    }
    if (target.terminated || !isHelper(helper.intValue)) { [self detach]; return; }
    disabled = NO;
    CGEventMask mask = CGEventMaskBit(kCGEventKeyDown) | CGEventMaskBit(kCGEventKeyUp)
                     | CGEventMaskBit(kCGEventFlagsChanged);
    port = CGEventTapCreateForPid(pid,kCGHeadInsertEventTap,kCGEventTapOptionDefault,
                                   mask,passthrough,&disabled);
    if (port) source = CFMachPortCreateRunLoopSource(NULL,port,0);
    if (!source || !hasKeyboardFilter(pid)) { [self fail]; return; }
    CFRunLoopAddSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);
    [self show:L("已接入飞书","Attached to Feishu") symbol:@"keyboard.fill"];
}
- (void)toggle:(id)sender {
    (void)sender;
    paused = !paused;
    pause.title = paused ? L("继续","Resume") : L("暂停","Pause");
    [self tick];
}
- (void)extend:(id)sender {
    (void)sender;
    deadline = clock_gettime_nsec_np(CLOCK_MONOTONIC) + 1800000000000ULL;
    [self tick];
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    NSArray *apps = [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.electron.lark"];
    if (apps.count != 1) {
        [NSApp activateIgnoringOtherApps:YES];
        report(L("请先打开飞书","Open Feishu first"),
               L("需要一个正在运行的飞书应用。","Exactly one instance of Feishu is required."));
        [NSApp terminate:nil]; return;
    }
    target = apps.firstObject;
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSMenu *menu = [NSMenu new];
    [menu addItemWithTitle:@"Keyboard Guard" action:nil keyEquivalent:@""];
    label = [menu addItemWithTitle:@"…" action:nil keyEquivalent:@""];
    remaining = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    pause = [menu addItemWithTitle:L("暂停","Pause") action:@selector(toggle:) keyEquivalent:@""];
    pause.target = self;
    [menu addItemWithTitle:L("重新计时 30 分钟","Restart 30-Minute Timer")
                    action:@selector(extend:) keyEquivalent:@""].target = self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:L("退出 Keyboard Guard","Quit Keyboard Guard")
                    action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    item.menu = menu;
    [self extend:nil];
    timer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        (void)t; [self tick];
    }];
    [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [timer invalidate]; [self detach];
    if (item) [NSStatusBar.systemStatusBar removeStatusItem:item];
}
@end
