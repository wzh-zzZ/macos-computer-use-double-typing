#import "Snapshot.h"
#import "GuardPolicy.h"
#import <time.h>

static BOOL zh;
#define L(a,b) (zh ? @a : @b)

typedef struct {
    pid_t pid;
    Comparator matcher;
    BOOL disabled;
    BOOL test;
    unsigned long copies, downs, physical, simulated;
} Session;

static uint64_t uptime(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW); }

// Called on the application's main run loop. Do not log or forward key data.
static CGEventRef filter(CGEventTapProxy proxy, CGEventType type, CGEventRef event, void *ctx) {
    (void)proxy;
    Session *s = ctx;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput)
        s->disabled = YES;
    if (s->disabled || !event || type != kCGEventKeyDown) {
        s->matcher = (Comparator){0};
        return event;
    }
    Stamp e = {
        .timestamp = CGEventGetTimestamp(event),
        .flags = CGEventGetFlags(event),
        .code = CGEventGetIntegerValueField(event, kCGKeyboardEventKeycode),
        .keyboard = CGEventGetIntegerValueField(event, kCGKeyboardEventKeyboardType),
        .source = CGEventGetIntegerValueField(event, kCGEventSourceUnixProcessID),
        .state = CGEventGetIntegerValueField(event, kCGEventSourceStateID),
        .target = CGEventGetIntegerValueField(event, kCGEventTargetUnixProcessID),
        .tag = CGEventGetIntegerValueField(event, kCGEventSourceUserData),
        .down = true,
        .autorepeat = CGEventGetIntegerValueField(event, kCGKeyboardEventAutorepeat) != 0,
    };
    // The app-local monitor and the PID-scoped tap already constrain the recipient.
    if (e.target == 0) e.target = s->pid;
    uint64_t now = uptime();
    if (s->test) {
        s->downs++;
        Comparator local = {0};
        exactCopy(&local,e,s->pid,now);
        if (local.arrived) s->physical++;
        if (exactCopy(&local,e,s->pid,now)) s->simulated++;
    }
    if (!exactCopy(&s->matcher, e, s->pid, now)) return event;
    s->copies++;
    return NULL;
}

static NSAlert *panel(NSString *title, NSString *details) {
    NSAlert *box = [NSAlert new];
    box.messageText = title;
    box.informativeText = details;
    box.icon = [NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:nil];
    return box;
}

static void report(NSString *title, NSString *details) {
    NSAlert *box = panel(title,details);
    [box addButtonWithTitle:L("关闭","Close")];
    [box runModal];
}

static int selfTest(void) {
    Session session = {.pid = getpid(), .test = YES};
    NSAlert *box = panel(L("键盘去重自检","Keyboard filter self-test"),
        L("只在下方输入框轻按一次 7，再按一次退格，最后点“结束测试”。原始按键正常传递，模拟副本只在内存中比较。",
          "Tap 7 once, then Backspace once. Select Finish. Original events pass through. Copies are compared only in memory."));
    [box addButtonWithTitle:L("结束测试","Finish")];
    NSView *content = [[NSView alloc] initWithFrame:NSMakeRect(0,0,330,96)];
    NSTextField *field = [[NSTextField alloc] initWithFrame:NSMakeRect(0,56,330,34)];
    field.bezelStyle = NSTextFieldRoundedBezel;
    field.font = [NSFont systemFontOfSize:20];
    field.placeholderString = L("仅在此处测试","Test here");
    NSTextField *status = [NSTextField wrappingLabelWithString:@""];
    status.frame = NSMakeRect(0,0,330,48);
    [content addSubview:field]; [content addSubview:status];
    box.accessoryView = content;
    box.window.initialFirstResponder = field;
    Session *live = &session;
    // Self-test never requests cross-process access. The event stays inside this app.
    NSEventMask types = NSEventMaskKeyDown | NSEventMaskKeyUp | NSEventMaskFlagsChanged;
    id monitor = [NSEvent addLocalMonitorForEventsMatchingMask:types handler:^NSEvent *(NSEvent *event) {
        CGEventRef native = event.CGEvent;
        if (event.window != box.window || !native) return event;
        return filter(NULL, CGEventGetType(native), native, live) ? event : nil;
    }];
    uint64_t started = uptime();
    NSTimer *timer = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        if (live->disabled || uptime()-started > 180000000000ULL) { [NSApp abortModal]; return; }
        if (live->matcher.arrived && uptime()-live->matcher.arrived > 20000000ULL)
            live->matcher = (Comparator){0};
        status.stringValue = [NSString stringWithFormat:
            L("实体按下 %lu 次 · 模拟副本识别 %lu 次\n实际重复事件 %lu 次",
              "Physical presses %lu · Simulated matches %lu\nObserved copies %lu"),
            live->physical,live->simulated,live->copies];
    }];
    [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSModalPanelRunLoopMode];
    [box runModal];
    [timer invalidate];
    [NSEvent removeMonitor:monitor];
    printf("self-test: downs=%lu physical=%lu simulated=%lu observed=%lu disabled=%d\n",
           session.downs,session.physical,session.simulated,session.copies,session.disabled);
    fflush(stdout);
    return session.disabled ? 2 : 0;
}

static NSRunningApplication *choose(void) {
    NSAlert *box = panel(L("选择要保护的应用","Select an application"),
        L("实验功能，仅持续 30 分钟。检测到多条控制记录时，尝试在所选应用中按时间戳和键码过滤副本。可能需要单独授权，请勿授予全机控制。自检无需授权。",
          "Experimental, 30 minutes. Multiple registrations may trigger event matching for the selected app. Grant access only to that app. Self-Test requires no permissions."));
    NSPopUpButton *menu = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0,0,320,30) pullsDown:NO];
    [menu addItemWithTitle:L("请选择应用…","Choose an app…")];
    for (NSRunningApplication *app in NSWorkspace.sharedWorkspace.runningApplications) {
        if (app.activationPolicy != NSApplicationActivationPolicyRegular ||
            app.processIdentifier <= 1 || app.processIdentifier == getpid() || !app.localizedName) continue;
        [menu addItemWithTitle:[NSString stringWithFormat:@"%@ (%d)",app.localizedName,app.processIdentifier]];
        menu.lastItem.representedObject = app;
    }
    box.accessoryView = menu;
    [box addButtonWithTitle:L("取消","Cancel")];
    [box addButtonWithTitle:L("开始","Start")];
    [box addButtonWithTitle:L("自检","Self-Test")];
    NSModalResponse choice = [box runModal];
    if (choice == NSAlertThirdButtonReturn) { selfTest(); return nil; }
    if (choice != NSAlertSecondButtonReturn) return nil;
    return menu.selectedItem.representedObject;
}

// macOS can silently remove key-down/up from the requested mask.
// A non-null port alone must not be reported as an active keyboard filter.
static BOOL hasKeyboardFilter(pid_t target) {
    CGEventTapInformation list[1024];
    uint32_t count = 0;
    if (CGGetEventTapList(1024,list,&count) != kCGErrorSuccess || count >= 1024) return NO;
    for (uint32_t i = 0; i < count; ++i) {
        if (list[i].tappingProcess == getpid() && list[i].processBeingTapped == target &&
            keyboardTap(list[i])) return YES;
    }
    return NO;
}

static int runGuard(NSRunningApplication *app) {
    if (!app || app.terminated) return 0;

    pid_t pid = app.processIdentifier;
    __block Session session = {.pid = pid};
    __block CFMachPortRef port = NULL;
    __block CFRunLoopSourceRef source = NULL;
    __block NSSet *registered = nil;
    __block NSNumber *owner = nil;
    __block NSString *failure = nil;
    __block int stable = 0;
    NSAlert *box = panel(app.localizedName, L("正在检查控制状态…","Checking control state…"));
    [box addButtonWithTitle:L("停止并退出","Stop and Quit")];
    NSTextField *status = [NSTextField wrappingLabelWithString:@""];
    status.frame = NSMakeRect(0,0,310,60);
    box.accessoryView = status;
    box.informativeText = L("仅限本次运行。退出后立即停止过滤。","Filtering ends when this window closes.");
    uint64_t start = uptime();
    void (^detach)(void) = ^{
        if (source) { CFRunLoopSourceInvalidate(source); CFRelease(source); source = NULL; }
        if (port) { CFMachPortInvalidate(port); CFRelease(port); port = NULL; }
        session.matcher = (Comparator){0};
    };
    NSTimer *timer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        uint64_t elapsed = (uptime()-start)/1000000000ULL;
        if (app.terminated || elapsed >= 1800) { [NSApp abortModal]; return; }
        if (session.disabled || (port && (!CGEventTapIsEnabled(port) || !hasKeyboardFilter(pid)))) {
            failure = L("系统已停用过滤。","The system disabled the filter.");
            [NSApp abortModal]; return;
        }
        Snapshot state = snapshot();
        NSNumber *current = guardOwner(state,pid);
        NSSet *ids = current ? state[current][@(pid)] : nil;
        if (!state || !current || ![current isEqual:owner] || ![registered isEqual:ids]) {
            detach();
            owner = current;
            registered = [ids copy];
            stable = 0;
        } else if (!port && ++stable >= 2) {
            if (!isHelper(current.intValue) || app.terminated) return;
            CGEventMask mask = CGEventMaskBit(kCGEventKeyDown) | CGEventMaskBit(kCGEventKeyUp)
                             | CGEventMaskBit(kCGEventFlagsChanged);
            port = CGEventTapCreateForPid(pid, kCGTailAppendEventTap, kCGEventTapOptionDefault,
                                          mask, filter, &session);
            if (port) source = CFMachPortCreateRunLoopSource(NULL, port, 0);
            if (!source || !hasKeyboardFilter(pid)) {
                failure = L("系统未允许应用级过滤。","Unable to attach the per-app filter.");
                [NSApp abortModal]; return;
            }
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, (__bridge CFStringRef)NSModalPanelRunLoopMode);
        }
        if (session.matcher.arrived && uptime()-session.matcher.arrived > 20000000ULL)
            session.matcher = (Comparator){0};
        NSString *mode = !state ? L("查询失败，已暂停","Scan failed, paused") :
            (port ? L("正在比对事件","Comparing events") : L("等待多条控制记录","Waiting for multiple registrations"));
        status.stringValue = [NSString stringWithFormat:L("%@\n已过滤 %lu 次 · 剩余 %llu 秒","%@\n%lu filtered · %llu seconds left"),
                              mode,session.copies,(unsigned long long)(1800-elapsed)];
    }];
    [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSModalPanelRunLoopMode];
    [box runModal];
    [timer invalidate];
    detach();
    if (failure) report(failure,L("已停止试验，控制服务保持运行。macOS 27.3 可在“隐私与安全性”中检查“覆盖系统与 App 防护”。仅选择目标应用。若不可用，请勿扩大权限。",
        "Stopped without resetting the control service. On macOS 27.3, check System & App Protection Override under Privacy & Security. Select the target app only. If unavailable, do not expand access."));
    return failure ? 2 : 0;
}

#import "Feishu.h"

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (geteuid() == 0) return 2;
        zh = [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
        [NSApplication sharedApplication];
        if (argc == 1) {
            [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
            __attribute__((objc_precise_lifetime)) FeishuSession *session = [FeishuSession new];
            NSApp.delegate = session;
            [NSApp run];
            return 0;
        }
        if (argc != 2 || (strcmp(argv[1],"--self-test") && strcmp(argv[1],"--choose"))) return 64;
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp activateIgnoringOtherApps:YES];
        if (argc == 2 && !strcmp(argv[1],"--self-test")) return selfTest();
        return runGuard(choose());
    }
}
