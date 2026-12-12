#import <Foundation/Foundation.h>
#import <notify.h>
#import <objc/runtime.h>
#import <objc/message.h>

// 只注入 SpringBoard。极速没开着的时候，dylib 拉不起自己，也关不掉自己。
// 这里按填写的时分秒窗口打开极速，以及点完总一键之后关掉再打开。

static NSString *const kPrefPath = @"/var/jb/var/mobile/Library/Preferences/com.bds.diandian.plist";
static NSString *const kBundleID = @"com.baidu.BaiduMobileInfo";

static BOOL g_enabled = NO;
static NSInteger g_hour = 0;
static NSInteger g_minute = 0;
static NSInteger g_secLo = 3;
static NSInteger g_secHi = 10;
static NSTimeInterval g_fireAt = 0;
static dispatch_source_t g_timer = NULL;

static void dd_clamp(void) {
    if (g_hour < 0) g_hour = 0;
    if (g_hour > 23) g_hour = 23;
    if (g_minute < 0) g_minute = 0;
    if (g_minute > 59) g_minute = 59;
    if (g_secLo < 0) g_secLo = 0;
    if (g_secLo > 59) g_secLo = 59;
    if (g_secHi < 0) g_secHi = 0;
    if (g_secHi > 59) g_secHi = 59;
    if (g_secHi < g_secLo) {
        NSInteger t = g_secLo;
        g_secLo = g_secHi;
        g_secHi = t;
    }
}

static void dd_save(void) {
    NSString *dir = kPrefPath.stringByDeletingLastPathComponent;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    [@{
        @"enabled": @(g_enabled),
        @"hour": @(g_hour),
        @"minute": @(g_minute),
        @"secFrom": @(g_secLo),
        @"secTo": @(g_secHi),
        @"fireAt": @(g_fireAt)
    } writeToFile:kPrefPath atomically:YES];
}

static void dd_load(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefPath];
    g_enabled = [prefs[@"enabled"] boolValue];
    g_hour = prefs[@"hour"] ? [prefs[@"hour"] integerValue] : 0;
    g_minute = prefs[@"minute"] ? [prefs[@"minute"] integerValue] : 0;
    g_secLo = prefs[@"secFrom"] ? [prefs[@"secFrom"] integerValue] : 3;
    g_secHi = prefs[@"secTo"] ? [prefs[@"secTo"] integerValue] : 10;
    g_fireAt = [prefs[@"fireAt"] doubleValue];
    dd_clamp();
}

static NSTimeInterval dd_next_fire(void) {
    dd_clamp();
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *start = [calendar startOfDayForDate:NSDate.date];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    uint32_t span = (uint32_t)(g_secHi - g_secLo + 1);
    NSTimeInterval offset = g_hour * 3600.0 + g_minute * 60.0 + g_secLo + arc4random_uniform(span);
    NSTimeInterval today = start.timeIntervalSince1970 + offset;
    if (today > now + 0.5) return today;
    NSDate *tomorrow = [calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:start options:0];
    return tomorrow.timeIntervalSince1970 + offset;
}

static void dd_open(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class workspaceClass = objc_getClass("LSApplicationWorkspace");
        SEL sharedSel = sel_registerName("defaultWorkspace");
        if (!workspaceClass || ![workspaceClass respondsToSelector:sharedSel]) return;
        id workspace = ((id (*)(id, SEL))objc_msgSend)(workspaceClass, sharedSel);
        SEL openSel = sel_registerName("openApplicationWithBundleID:");
        if ([workspace respondsToSelector:openSel]) {
            ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace, openSel, kBundleID);
        }
    });
}

static void dd_kill(void) {
    Class serviceClass = objc_getClass("FBSSystemService");
    if (!serviceClass) return;
    SEL sharedSel = sel_registerName("sharedService");
    if (![serviceClass respondsToSelector:sharedSel]) return;
    id service = ((id (*)(id, SEL))objc_msgSend)(serviceClass, sharedSel);
    SEL killSel = sel_registerName("terminateApplication:forReason:andReport:withDescription:");
    if (![service respondsToSelector:killSel]) return;
    ((void (*)(id, SEL, id, int, BOOL, id))objc_msgSend)(service, killSel, kBundleID, 1, NO, @"diandian");
}

static void dd_arm(void) {
    dd_load();
    g_enabled = YES;
    g_fireAt = dd_next_fire();
    dd_save();
}

static void dd_disarm(void) {
    dd_load();
    g_enabled = NO;
    dd_save();
}

static void dd_relaunch(void) {
    dd_kill();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        dd_open();
    });
}

static void dd_tick(void) {
    if (!g_enabled) return;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    if (g_fireAt < now - 30.0) {
        g_fireAt = dd_next_fire();
        dd_save();
        return;
    }
    if (now + 0.4 >= g_fireAt && now < g_fireAt + 2.5) {
        g_fireAt = dd_next_fire();
        dd_save();
        dd_open();
    }
}

static void dd_start(void) {
    dd_load();
    int armToken = 0, disarmToken = 0, relaunchToken = 0;
    dispatch_queue_t queue = dispatch_get_global_queue(QOS_CLASS_UTILITY, 0);
    notify_register_dispatch("com.bds.diandian.arm", &armToken, queue, ^(int token) {
        (void)token;
        dd_arm();
    });
    notify_register_dispatch("com.bds.diandian.disarm", &disarmToken, queue, ^(int token) {
        (void)token;
        dd_disarm();
    });
    notify_register_dispatch("com.bds.diandian.relaunch", &relaunchToken, queue, ^(int token) {
        (void)token;
        dd_relaunch();
    });
    g_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    dispatch_source_set_timer(g_timer, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC, (uint64_t)(0.2 * NSEC_PER_SEC));
    dispatch_source_set_event_handler(g_timer, ^{ dd_tick(); });
    dispatch_resume(g_timer);
}

__attribute__((constructor))
static void diandian_init(void) {
    @autoreleasepool {
        NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
        if (![bundleID isEqualToString:@"com.apple.springboard"]) return;
        dd_start();
    }
}
