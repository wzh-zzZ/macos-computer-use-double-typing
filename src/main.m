#import <Cocoa/Cocoa.h>
#import <libproc.h>
#import <signal.h>
#import <unistd.h>
#import "Policy.h"

static BOOL chinese;
#define L(zh,en) (chinese ? @zh : @en)

static BOOL isHelper(pid_t pid) {
    char path[PROC_PIDPATHINFO_MAXSIZE] = {};
    if (pid <= 1 || proc_pidpath(pid, path, sizeof(path)) <= 0) return NO;
    NSString *expected = [NSHomeDirectory() stringByAppendingPathComponent:
        @".codex/computer-use/Codex Computer Use.app/Contents/MacOS/SkyComputerUseService"];
    return [expected isEqualToString:[NSString stringWithUTF8String:path]];
}

static Snapshot snapshot(void) {
    CGEventTapInformation taps[1024];
    uint32_t n = 0;
    if (CGGetEventTapList(1024, taps, &n) != kCGErrorSuccess || n >= 1024) return nil;
    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    for (uint32_t i = 0; i < n; ++i) {
        CGEventTapInformation tap = taps[i];
        if (!keyboardTap(tap) || !isHelper(tap.tappingProcess)) continue;
        NSRunningApplication *target =
            [NSRunningApplication runningApplicationWithProcessIdentifier:tap.processBeingTapped];
        if (!target || [target.bundleIdentifier hasPrefix:@"com.apple.ViewBridge"] ||
            [target.executableURL.lastPathComponent isEqualToString:@"ViewBridgeAuxiliary"]) continue;
        NSNumber *pid = @(tap.tappingProcess);
        NSNumber *app = @(tap.processBeingTapped);
        if (!map[pid]) map[pid] = [NSMutableDictionary dictionary];
        NSMutableDictionary *apps = map[pid];
        if (!apps[app]) apps[app] = [NSMutableSet set];
        [apps[app] addObject:@(tap.eventTapID)];
    }
    return map;
}

static NSString *summary(Snapshot state) {
    NSMutableArray *lines = [NSMutableArray array];
    for (NSNumber *helper in state) {
        for (NSNumber *app in state[helper]) {
            NSString *name = [NSRunningApplication runningApplicationWithProcessIdentifier:
                              app.intValue].localizedName ?: @"?";
            name = [[name componentsSeparatedByCharactersInSet:
                       NSCharacterSet.controlCharacterSet] componentsJoinedByString:@" "];
            [lines addObject:[NSString stringWithFormat:@"%@  × %lu", name,
                              (unsigned long)state[helper][app].count]];
        }
    }
    return [lines componentsJoinedByString:@"\n"];
}

static BOOL alert(NSString *title, NSString *body, BOOL ask) {
    NSAlert *box = [NSAlert new];
    box.messageText = title;
    box.informativeText = body;
    NSImage *icon = [NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:nil];
    if (icon) box.icon = icon;
    [box addButtonWithTitle:ask ? L("取消","Cancel") : L("好","OK")];
    if (ask) {
        NSButton *reset = [box addButtonWithTitle:L("重置桌面控制","Reset Computer Use")];
        reset.hasDestructiveAction = YES;
        box.buttons.firstObject.keyEquivalent = @"\r";
        reset.keyEquivalent = @"";
    }
    [NSApp activateIgnoringOtherApps:YES];
    return [box runModal] == NSAlertSecondButtonReturn;
}

static BOOL confirmReset(Snapshot state, BOOL gui) {
    NSString *warning = L("仅在实体按键重复时使用。此操作会中断该服务的所有桌面控制任务，电脑历史记录可能暂停。请先保存工作。",
        "Use only for repeated physical keystrokes. This interrupts all desktop control tasks using the helper and may pause Computer History. Save your work first.");
    if (gui) {
        NSString *message = [NSString stringWithFormat:@"%@\n\n%@", summary(state), warning];
        return alert(L("重置桌面控制？","Reset Computer Use?"), message, YES);
    }
    if (!isatty(STDIN_FILENO) || !isatty(STDOUT_FILENO)) return NO;
    printf("%s\n%s", warning.UTF8String,
           L("输入 RESET 确认，直接回车取消。","Type RESET to confirm or press Return to cancel. ").UTF8String);
    fflush(stdout);
    char answer[32];
    return fgets(answer, sizeof(answer), stdin) && strcmp(answer,"RESET\n") == 0;
}

static NSString *explain(Outcome r) {
    switch (r) {
        case NoMatch: return L("未检测到同一服务对同一应用的多条键盘记录。未执行重置。","No matching pair of keyboard taps. No reset performed.");
        case Ambiguous: return L("检测到多个控制服务，已停止操作。","Multiple matching helpers. No reset performed.");
        case StateChanged: return L("控制状态已变化，已停止操作。","Control state changed. No reset performed.");
        case Cancelled: return L("已取消重置。","Reset cancelled.");
        case ScanFailed: return L("无法完整检查键盘控制记录。","Could not inspect all event taps.");
        case StopFailed: return L("未能停止辅助服务。","Could not stop the helper.");
        case Unverified: return L("已请求停止，未能确认记录已清除。","Stop requested. Could not verify cleanup.");
        case Cleared: return L("控制记录已清除。请在原输入框轻按一次 7，再按一次退格。","Taps cleared. In the original field, tap 7 once and then press Backspace once.");
    }
    return @"?";
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        chinese = [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
        BOOL gui = argc == 1;
        BOOL check = argc == 2 && !strcmp(argv[1], "--check");
        if (!gui && !check && !(argc == 2 && !strcmp(argv[1], "--reset"))) return 64;
        if (geteuid() == 0) { fputs("Run as your normal user.\n", stderr); return 2; }
        if (gui) {
            [NSApplication sharedApplication];
            [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        }
        Snapshot before = snapshot();
        if (!gui && before) {
            printf("helpers=%lu repeated=%s\n", (unsigned long)before.count,
                   repeated(before) ? "yes" : "no");
            if (before.count) puts(summary(before).UTF8String);
            if (check) return 0;
        }
        Outcome result = recover(before, ^{ return snapshot(); },
            ^BOOL(pid_t pid) { return isHelper(pid); },
            ^BOOL{ return confirmReset(before, gui); },
            ^BOOL(pid_t pid) { return kill(pid, SIGTERM) == 0; },
            ^BOOL(pid_t pid) {
                for (int i = 0; i < 30; i++) {
                    usleep(100000);
                    Snapshot now = snapshot();
                    if (now && !now.count && !isHelper(pid)) return YES;
                }
                return NO;
            });
        if (gui && result != Cancelled)
            alert(L("键盘输入恢复","Keyboard Recovery"), explain(result), NO);
        if (!gui) puts(explain(result).UTF8String);
        return (result == NoMatch || result == Cancelled || result == Cleared) ? 0 : 2;
    }
}
