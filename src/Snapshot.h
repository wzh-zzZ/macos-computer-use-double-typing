#pragma once
#import <Cocoa/Cocoa.h>
#import <libproc.h>
#import "Policy.h"

static BOOL isHelper(pid_t pid) {
    char path[PROC_PIDPATHINFO_MAXSIZE] = {};
    if (pid <= 1 || proc_pidpath(pid, path, sizeof(path)) <= 0) return NO;
    NSString *expected = [NSHomeDirectory() stringByAppendingPathComponent:
        @".codex/computer-use/Codex Computer Use.app/Contents/MacOS/SkyComputerUseService"];
    return [expected isEqualToString:[NSString stringWithUTF8String:path]];
}

static Snapshot snapshotWithOwn(NSMutableSet<NSNumber *> *own) {
    CGEventTapInformation taps[1024];
    uint32_t n = 0;
    if (CGGetEventTapList(1024, taps, &n) != kCGErrorSuccess || n >= 1024) return nil;
    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    for (uint32_t i = 0; i < n; ++i) {
        CGEventTapInformation tap = taps[i];
        if (!keyboardTap(tap)) continue;
        if (tap.tappingProcess == getpid()) {
            [own addObject:@(tap.processBeingTapped)];
            continue;
        }
        if (!isHelper(tap.tappingProcess)) continue;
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

static inline Snapshot snapshot(void) { return snapshotWithOwn(nil); }
