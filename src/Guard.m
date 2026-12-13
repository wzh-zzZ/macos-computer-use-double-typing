#import <Cocoa/Cocoa.h>
#import <ServiceManagement/ServiceManagement.h>
#import "Engine.h"

static NSInteger language;
#define L(sc,tc,en) (language == 1 ? @sc : (language == 2 ? @tc : @en))
#define APPNAME L("轻键","輕鍵","KeyOnce")
#define PREF NSUserDefaults.standardUserDefaults

static NSTextField *label(NSString *text, NSFont *font, NSColor *color) {
    NSTextField *v = [NSTextField labelWithString:text];
    v.font = font;
    v.textColor = color;
    v.lineBreakMode = NSLineBreakByTruncatingTail;
    [v setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    return v;
}

static NSStackView *stack(NSArray *children, BOOL horizontal, CGFloat spacing) {
    NSStackView *v = [NSStackView stackViewWithViews:children];
    v.orientation = horizontal ? NSUserInterfaceLayoutOrientationHorizontal : NSUserInterfaceLayoutOrientationVertical;
    v.alignment = horizontal ? NSLayoutAttributeCenterY : NSLayoutAttributeLeading;
    v.spacing = spacing;
    return v;
}

static NSView *row(NSString *name, NSString *detail, NSSwitch *toggle) {
    toggle.accessibilityLabel = name;
    toggle.accessibilityHelp = detail;
    NSTextField *title = label(name, [NSFont systemFontOfSize:13], NSColor.labelColor);
    NSStackView *text = stack(@[title], NO, 3);
    if (detail.length) {
        NSTextField *sub = [NSTextField wrappingLabelWithString:detail];
        sub.font = [NSFont systemFontOfSize:12];
        sub.textColor = NSColor.secondaryLabelColor;
        [sub.widthAnchor constraintEqualToConstant:336].active = YES;
        [text addArrangedSubview:sub];
    }
    [text.widthAnchor constraintEqualToConstant:336].active = YES;
    NSStackView *v = stack(@[text,toggle], YES, 12);
    [v.heightAnchor constraintGreaterThanOrEqualToConstant:30].active = YES;
    return v;
}

static NSBox *group(NSArray<NSView *> *rows) {
    NSBox *box = [NSBox new];
    box.titlePosition = NSNoTitle;
    box.contentViewMargins = NSZeroSize;
    NSStackView *body = stack(@[], NO, 8);
    for (NSView *v in rows) {
        if (body.arrangedSubviews.count) {
            NSBox *line = [NSBox new];
            line.boxType = NSBoxSeparator;
            [body addArrangedSubview:line];
            [line.widthAnchor constraintEqualToAnchor:body.widthAnchor].active = YES;
        }
        [body addArrangedSubview:v];
    }
    NSView *holder = box.contentView;
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [holder addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [body.topAnchor constraintEqualToAnchor:holder.topAnchor constant:10],
        [body.bottomAnchor constraintEqualToAnchor:holder.bottomAnchor constant:-10],
        [body.leadingAnchor constraintEqualToAnchor:holder.leadingAnchor constant:14],
        [body.trailingAnchor constraintEqualToAnchor:holder.trailingAnchor constant:-14]
    ]];
    return box;
}

@interface Guard : NSObject <NSApplicationDelegate, NSWindowDelegate> {
    Engine *engine;
    NSWindow *window;
    NSStatusItem *item;
    NSString *currentSymbol;
    NSMenuItem *summary, *power;
    NSTextField *status, *detail;
    NSSwitch *enabled, *single, *visible, *login;
    NSButton *retry;
    NSTimer *timer;
}
@end

@implementation Guard
- (NSSwitch *)toggle:(SEL)action on:(BOOL)on {
    NSSwitch *s = [NSSwitch new];
    s.target = self;
    s.action = action;
    s.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    return s;
}
- (void)settingsWindow {
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,460,426)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable
        backing:NSBackingStoreBuffered defer:NO];
    window.title = L("轻键设置","輕鍵設定","KeyOnce Settings");
    window.releasedWhenClosed = NO;
    window.delegate = self;
    enabled = [self toggle:@selector(changePower:) on:![PREF boolForKey:@"Paused"]];
    single = [self toggle:@selector(changeScope:) on:[PREF boolForKey:@"IncludeSingle"]];
    visible = [self toggle:@selector(changeIcon:) on:![PREF boolForKey:@"HideIcon"]];
    login = [self toggle:@selector(changeLogin:) on:NO];
    NSImageView *icon = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    icon.imageScaling = NSImageScaleProportionallyUpOrDown;
    [icon.widthAnchor constraintEqualToConstant:64].active = YES;
    [icon.heightAnchor constraintEqualToConstant:64].active = YES;
    icon.accessibilityElement = NO;
    status = label(L("轻键 · 重复输入修复","輕鍵 · 重複輸入修復","KeyOnce · Duplicate Input Repair"),
                   [NSFont systemFontOfSize:17 weight:NSFontWeightSemibold],NSColor.labelColor);
    detail = label(@"", [NSFont systemFontOfSize:12],NSColor.secondaryLabelColor);
    [detail.widthAnchor constraintEqualToConstant:330].active = YES;
    NSStackView *header = stack(@[icon,stack(@[status,detail],NO,4)],YES,10);
    NSBox *scope = group(@[
        row(L("自动保护","自動保護","Automatic protection"),
            L("检测到重复注册时，自动接入受控应用。","偵測到重複註冊時，自動接入受控 App。",
              "Connect when Computer Use has multiple keyboard registrations for an app."), enabled),
        row(L("包括只有一条键盘注册的应用","包括只有一筆鍵盤註冊的 App","Include apps with a single registration"),
            L("仅在这些应用也出现重复输入时开启。","僅在這些 App 也出現重複輸入時開啟。",
              "Enable only if typing also repeats in these apps."),single)
    ]);
    NSBox *general = group(@[
        row(L("登录时打开","登入時開啟","Open at login"),nil,login),
        row(L("在菜单栏中显示","在選單列中顯示","Show in menu bar"),
            L("隐藏后，重新打开“轻键”可返回设置。","隱藏後，重新開啟「輕鍵」可返回設定。",
              "If hidden, open KeyOnce again for settings."),visible)
    ]);
    NSButton *help = [NSButton buttonWithTitle:L("权限说明…","權限說明…","Permissions…")
                                        target:self action:@selector(help:)];
    retry = [NSButton buttonWithTitle:L("重试","重試","Retry") target:self action:@selector(retry:)];
    NSButton *quit = [NSButton buttonWithTitle:L("退出","結束","Quit") target:NSApp action:@selector(terminate:)];
    NSView *space = [NSView new];
    NSStackView *buttons = stack(@[help,retry,space,quit],YES,8);
    NSStackView *content = stack(@[header,scope,general,buttons],NO,14);
    [general.widthAnchor constraintEqualToAnchor:scope.widthAnchor].active = YES;
    [buttons.widthAnchor constraintEqualToAnchor:scope.widthAnchor].active = YES;
    content.edgeInsets = NSEdgeInsetsMake(12,20,18,20);
    NSSize fit = content.fittingSize;
    window.contentView = content;
    [window setContentSize:fit];
    [window center];
}
- (void)refreshLogin {
    SMAppServiceStatus state = SMAppService.mainAppService.status;
    login.state = state == SMAppServiceStatusEnabled || state == SMAppServiceStatusRequiresApproval;
}
- (void)changeLogin:(id)sender {
    (void)sender;
    NSError *error = nil;
    SMAppService *service = SMAppService.mainAppService;
    BOOL ok = login.state ? [service registerAndReturnError:&error] : [service unregisterAndReturnError:&error];
    [self refreshLogin];
    if (ok && service.status != SMAppServiceStatusRequiresApproval) return;
    NSAlert *alert = [NSAlert new];
    alert.messageText = L("检查登录项","檢查登入項目","Check Login Items");
    alert.informativeText = error.localizedDescription ?:
        L("请在系统设置中允许“轻键”登录时打开。","請在系統設定中允許「輕鍵」登入時開啟。",
          "Allow KeyOnce to open at login in System Settings.");
    [alert addButtonWithTitle:L("打开登录项","開啟登入項目","Open Login Items")];
    [alert addButtonWithTitle:L("取消","取消","Cancel")];
    [alert beginSheetModalForWindow:window completionHandler:^(NSModalResponse response) {
        if (response == NSAlertFirstButtonReturn) [SMAppService openSystemSettingsLoginItems];
    }];
}
- (void)help:(id)sender {
    (void)sender;
    NSAlert *a = [NSAlert new];
    a.messageText = L("只授权需要保护的应用","只授權需要保護的 App","Allow access to affected apps only");
    a.informativeText = L(
        "在系统设置的“隐私与安全性”中，检查“覆盖系统与 App 防护”或“辅助功能”。如可单独选择，请仅允许“轻键”访问受影响的应用，再点“重试”。\n\n无需授权控制整部 Mac。工具原样传递事件，不记录输入内容。",
        "在系統設定的「隱私權與安全性」中，檢查「覆蓋系統與 App 防護」或「輔助使用」。如可個別選取，請僅允許「輕鍵」存取受影響的 App，再按「重試」。\n\n無需授權控制整部 Mac。工具原樣傳遞事件，不記錄輸入內容。",
        "In System Settings, check Privacy & Security for System & App Protection Override or Accessibility. Where available, select only the affected apps for KeyOnce, then click Retry.\n\nDo not grant full control of your Mac. Events pass through unchanged. Input is never recorded.");
    [a addButtonWithTitle:L("好","好","OK")];
    [a beginSheetModalForWindow:window completionHandler:nil];
}
- (void)render {
    NSMutableArray *live = [NSMutableArray array], *issues = [NSMutableArray array];
    for (Route *r in engine.routes.allValues) {
        NSString *name = r.app.localizedName ?: r.app.bundleIdentifier;
        if (r.failed) [issues addObject:name];
        else if (r.connected) [live addObject:name];
    }
    for (NSMutableArray *names in @[live,issues]) [names sortUsingSelector:@selector(localizedStandardCompare:)];
    NSString *heading = L("等待电脑控制","等待電腦控制","Waiting for Computer Use");
    NSString *hint = L("检测到匹配的应用后会自动接入。","偵測到符合條件的 App 後會自動接入。",
                       "Matching apps will connect automatically.");
    if (!enabled.state) {
        heading = L("保护已暂停","保護已暫停","Protection paused");
        hint = L("开启自动保护以继续。","開啟自動保護以繼續。","Turn on automatic protection to resume.");
    } else if (engine.scanFailed) {
        heading = L("检查失败","檢查失敗","Unable to check apps");
        hint = L("已断开连接，正在重试。","已中斷連線，正在重試。","Disconnected. Retrying automatically.");
    } else if (issues.count || live.count) {
        heading = [NSString stringWithFormat:L("已接入 %lu 个应用","已接入 %lu 個 App","Connected apps · %lu"),(unsigned long)live.count];
        hint = [live componentsJoinedByString:@", "];
        if (issues.count) {
            if (!live.count) heading = L("无法接入","無法接入","Unable to connect");
            hint = [L("未接入 · ","未接入 · ","Unavailable · ") stringByAppendingString:[issues componentsJoinedByString:@", "]];
        }
    } else if (engine.routes.count) {
        heading = L("正在核对应用","正在核對 App","Checking apps");
    }
    NSString *line = issues.count ? hint : (live.count ?
        [NSString stringWithFormat:@"%@ · %@",heading,hint] : heading);
    if (![detail.stringValue isEqual:line]) detail.stringValue = line;
    detail.toolTip = hint;
    retry.hidden = !(issues.count || engine.scanFailed);
    single.enabled = enabled.state;
    if (!item) return;
    NSString *symbol = issues.count || engine.scanFailed ? @"exclamationmark.triangle" :
                       !enabled.state ? @"pause.circle" : live.count ? @"keyboard.fill" : @"keyboard";
    if (![currentSymbol isEqual:symbol]) {
        item.button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:APPNAME];
        currentSymbol = symbol;
    }
    summary.title = issues.count ? hint : heading;
    power.title = enabled.state ? L("暂停保护","暫停保護","Pause Protection") : L("继续保护","繼續保護","Resume Protection");
    item.button.toolTip = [NSString stringWithFormat:@"%@ · %@",APPNAME,summary.title];
}
- (void)tick {
    [timer invalidate];
    timer = nil;
    if (enabled.state) {
        [engine scan:single.state != 0];
        NSTimeInterval interval = engine.routes.count ? 0.5 : 2.0;
        timer = [NSTimer timerWithTimeInterval:interval repeats:NO block:^(NSTimer *t) {
            (void)t;
            [self tick];
        }];
        timer.tolerance = interval * 0.1;
        [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
    } else [engine clear];
    [self render];
}
- (void)retry:(id)sender {
    (void)sender;
    for (NSNumber *pid in engine.routes.allKeys)
        if (engine.routes[pid].failed) [engine.routes removeObjectForKey:pid];
    [self tick];
}
- (void)changePower:(id)sender {
    if (sender != enabled) enabled.state = !enabled.state;
    [PREF setBool:!enabled.state forKey:@"Paused"];
    [self tick];
}
- (void)changeScope:(id)sender {
    (void)sender;
    [PREF setBool:single.state forKey:@"IncludeSingle"];
    [self tick];
}
- (void)changeIcon:(id)sender {
    if (sender) [PREF setBool:!visible.state forKey:@"HideIcon"];
    if (!visible.state) {
        if (item) [NSStatusBar.systemStatusBar removeStatusItem:item];
        item = nil; currentSymbol = nil;
        return;
    }
    if (item) return;
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSMenu *menu = [NSMenu new];
    summary = [menu addItemWithTitle:APPNAME action:nil keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    power = [menu addItemWithTitle:@"" action:@selector(changePower:) keyEquivalent:@""];
    power.target = self;
    [menu addItemWithTitle:L("设置…","設定…","Settings…") action:@selector(show:) keyEquivalent:@","].target = self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:L("退出轻键","結束輕鍵","Quit KeyOnce")
                    action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    item.menu = menu;
    [self render];
}
- (void)show:(id)sender {
    (void)sender;
    [self refreshLogin];
    [window makeKeyAndOrderFront:nil];
    if (@available(macOS 14, *)) [NSApp activate];
    else [NSApp activateIgnoringOtherApps:YES];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
    (void)app; (void)flag;
    [self show:nil]; return NO;
}
- (void)windowDidBecomeKey:(NSNotification *)notification {
    (void)notification; [self refreshLogin];
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    NSAppleEventDescriptor *event = NSAppleEventManager.sharedAppleEventManager.currentAppleEvent;
    BOOL background = [event paramDescriptorForKeyword:keyAELaunchedAsLogInItem] != nil ||
                      [event paramDescriptorForKeyword:keyAEPropData].enumCodeValue == keyAELaunchedAsLogInItem;
    engine = [Engine new];
    [self settingsWindow];
    NSMenu *main = [NSMenu new], *app = [NSMenu new];
    [main addItemWithTitle:APPNAME action:nil keyEquivalent:@""].submenu = app;
    [app addItemWithTitle:L("设置…","設定…","Settings…") action:@selector(show:) keyEquivalent:@","].target = self;
    [app addItemWithTitle:L("关闭窗口","關閉視窗","Close Window") action:@selector(performClose:) keyEquivalent:@"w"].target = window;
    [app addItem:NSMenuItem.separatorItem];
    [app addItemWithTitle:L("退出轻键","結束輕鍵","Quit KeyOnce")
                   action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    NSApp.mainMenu = main;
    [self changeIcon:nil];
    [self tick];
    if (!background) [self show:nil];
}
- (void)applicationWillTerminate:(NSNotification *)note {
    (void)note; [timer invalidate]; [engine clear];
    if (item) [NSStatusBar.systemStatusBar removeStatusItem:item];
}
@end

int main(void) {
    @autoreleasepool {
        if (geteuid() == 0) return 2;
        NSString *locale = NSBundle.mainBundle.preferredLocalizations.firstObject;
        language = [locale hasPrefix:@"zh-Hant"] ? 2 : [locale hasPrefix:@"zh"] ? 1 : 0;
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) Guard *delegate = [Guard new];
        NSApp.delegate = delegate;
        [NSApp run];
    }
    return 0;
}
