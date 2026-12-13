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

static BOOL authorization(void) {
    if (AXIsProcessTrusted()) return YES;
    NSAlert *request = panel(L("辅助功能权限","Accessibility access"),
        L("仅在同意授权时继续。此权限允许控制其他应用。请在系统设置中为 Keyboard Guard 开启辅助功能。可随时撤销。",
          "This permission can control other apps. If you agree, enable Keyboard Guard under Accessibility in System Settings. You can revoke this later."));
    [request addButtonWithTitle:L("取消","Cancel")];
    [request addButtonWithTitle:L("请求授权","Request Access")];
    if ([request runModal] != NSAlertSecondButtonReturn) return NO;
    NSDictionary *opts = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES};
    if (AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)opts)) return YES;
    NSAlert *retry = panel(L("等待手动授权","Waiting for permission"),
        L("完成授权后，请点“重新检查”。如果权限尚未生效，请退出后重新打开。",
          "Select Check Again after allowing access. Reopen the app if required."));
    [retry addButtonWithTitle:L("重新检查","Check Again")];
    [retry addButtonWithTitle:L("退出","Quit")];
    return [retry runModal] == NSAlertFirstButtonReturn && AXIsProcessTrusted();
}

static int selfTest(void) {
    if (!authorization()) return 2;
    Session session = {.pid = getpid(), .test = YES};
    CGEventMask mask = CGEventMaskBit(kCGEventKeyDown) | CGEventMaskBit(kCGEventKeyUp)
                     | CGEventMaskBit(kCGEventFlagsChanged);
    CFMachPortRef tap = CGEventTapCreateForPid(session.pid,kCGTailAppendEventTap,
        kCGEventTapOptionDefault,mask,filter,&session);
    CFRunLoopSourceRef source = tap ? CFMachPortCreateRunLoopSource(NULL,tap,0) : NULL;
    if (!source) {
        if (tap) CFRelease(tap);
        report(L("自检无法启动","Self-test unavailable"),
               L("请检查辅助功能权限。","Check Accessibility permissions."));
        return 2;
    }
    CFRunLoopAddSource(CFRunLoopGetCurrent(),source,(__bridge CFStringRef)NSModalPanelRunLoopMode);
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
    CFRunLoopSourceInvalidate(source); CFRelease(source);
    CFMachPortInvalidate(tap); CFRelease(tap);
    printf("self-test: downs=%lu physical=%lu simulated=%lu observed=%lu disabled=%d\n",
           session.downs,session.physical,session.simulated,session.copies,session.disabled);
    fflush(stdout);
    return session.disabled ? 2 : 0;
}

static NSRunningApplication *choose(void) {
    NSAlert *box = panel(L("选择要保护的应用","Select an application"),
        L("实验功能，仅持续 30 分钟。检测到同一应用有多条控制记录时，比对相邻按键事件的时间戳与键码，尝试过滤完全相同的副本。不会重启控制服务。请勿在敏感输入场景使用。",
          "Experimental, 30 minutes. With multiple control registrations, compare adjacent event timestamps and key codes to filter exact copies. The control service stays running. Avoid sensitive input."));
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

static int runGuard(NSRunningApplication *app) {
    if (!app || app.terminated) return 0;
    if (!authorization()) return 2;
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
        if (session.disabled || (port && !CGEventTapIsEnabled(port))) {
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
            if (!source) {
                failure = L("无法创建应用级过滤器。","Unable to attach the per-app filter.");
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
    if (failure) report(failure,L("桌面控制服务未重置。","The control service was left running."));
    return failure ? 2 : 0;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (geteuid() == 0) return 2;
        zh = [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp activateIgnoringOtherApps:YES];
        if (argc == 2 && !strcmp(argv[1],"--self-test")) return selfTest();
        return runGuard(choose());
    }
}
