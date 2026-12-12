#import <Foundation/Foundation.h>
#import <notify.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

// 只注入 SpringBoard。极速没开着的时候，dylib 拉不起自己，也关不掉自己。
// 这里按填写的时分秒窗口打开极速，以及点完总一键之后关掉再打开。

static NSString *const kPrefPathJB = @"/var/jb/var/mobile/Library/Preferences/com.bds.diandian.plist";
static NSString *const kPrefPathTmp = @"/tmp/com.bds.diandian.plist";
static NSString *const kBundleID = @"com.baidu.BaiduMobileInfo";
static NSString *const kScheduleName = @"com.bds.diandian.schedule";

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

static NSDictionary *dd_prefs_dict(void) {
    return @{
        @"enabled": @(g_enabled),
        @"hour": @(g_hour),
        @"minute": @(g_minute),
        @"secFrom": @(g_secLo),
        @"secTo": @(g_secHi),
        @"fireAt": @(g_fireAt)
    };
}

static void dd_save(void) {
    NSDictionary *prefs = dd_prefs_dict();
    for (NSString *path in @[kPrefPathJB, kPrefPathTmp]) {
        [[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent
                                  withIntermediateDirectories:YES attributes:nil error:nil];
        [prefs writeToFile:path atomically:YES];
    }
}

static void dd_apply_prefs(NSDictionary *prefs) {
    if (![prefs isKindOfClass:NSDictionary.class]) return;
    if (prefs[@"enabled"]) g_enabled = [prefs[@"enabled"] boolValue];
    if (prefs[@"hour"]) g_hour = [prefs[@"hour"] integerValue];
    if (prefs[@"minute"]) g_minute = [prefs[@"minute"] integerValue];
    if (prefs[@"secFrom"]) g_secLo = [prefs[@"secFrom"] integerValue];
    if (prefs[@"secTo"]) g_secHi = [prefs[@"secTo"] integerValue];
    if (prefs[@"fireAt"]) g_fireAt = [prefs[@"fireAt"] doubleValue];
    dd_clamp();
}

static BOOL dd_apply_notify_state(void) {
    int token = 0;
    uint64_t state = 0;
    if (notify_register_check(kScheduleName.UTF8String, &token) != NOTIFY_STATUS_OK) return NO;
    if (notify_get_state(token, &state) != NOTIFY_STATUS_OK) return NO;
    if ((state & (1ULL << 32)) == 0) return NO;
    g_hour = (NSInteger)(state & 0xff);
    g_minute = (NSInteger)((state >> 8) & 0xff);
    g_secLo = (NSInteger)((state >> 16) & 0xff);
    g_secHi = (NSInteger)((state >> 24) & 0xff);
    dd_clamp();
    return YES;
}

static void dd_load(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefPathTmp];
    if (!prefs.count) prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefPathJB];
    dd_apply_prefs(prefs);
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
        id workspace = nil;
        if (workspaceClass && [workspaceClass respondsToSelector:sharedSel]) {
            workspace = ((id (*)(id, SEL))objc_msgSend)(workspaceClass, sharedSel);
        }
        if (workspace) {
            SEL openOpts = sel_registerName("openApplicationWithBundleID:options:error:");
            if ([workspace respondsToSelector:openOpts]) {
                ((BOOL (*)(id, SEL, id, id, id *))objc_msgSend)(workspace, openOpts, kBundleID, @{}, NULL);
                return;
            }
            SEL openSel = sel_registerName("openApplicationWithBundleID:");
            if ([workspace respondsToSelector:openSel]) {
                ((BOOL (*)(id, SEL, id))objc_msgSend)(workspace, openSel, kBundleID);
                return;
            }
        }
        void *handle = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
        if (!handle) return;
        Boolean (*launch)(CFStringRef, Boolean) = dlsym(handle, "SBSLaunchApplicationWithIdentifier");
        if (launch) launch((__bridge CFStringRef)kBundleID, false);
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
    dd_apply_notify_state();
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
    if (now + 0.8 >= g_fireAt && now < g_fireAt + 5.0) {
        NSTimeInterval fired = g_fireAt;
        g_fireAt = dd_next_fire();
        dd_save();
        if (fired > 1) dd_open();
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
