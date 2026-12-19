#import <UIKit/UIKit.h>
#import <sys/stat.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>

// 只注入 SpringBoard。亮屏后等 2 秒再解锁，确认解开后再等 2 秒才打开一次极速。
// 12.17.30：屏幕关着时改走 _simulateLockButtonPress。查不到或屏幕已亮时仍用 turnOn，来源 2。其余时序不变。
// 12.17.29：自动亮屏的来源从 0 改成 2。其余时序不变。
// 12.17.28：加载时挂住 turnOnScreenFullyWithBacklightSource:，亮屏来源写进系统版本那一行。原方法照常调用。
// 12.17.27：亮屏后 0.5 秒调用 setInScreenOffMode:NO。等 2 秒再解锁，确认解开后再等 2 秒才打开。
// 12.17.26：亮屏 2 秒后、解锁前，只读列出锁屏界面里带 screenOff / screenOn 的方法。系统版本那一行改写成方法列表。不改亮屏、解锁、打开。
// 12.17.25：亮屏 2 秒后、解锁前，只读记下屏幕关闭模式和锁屏、系统外观。不改亮屏、解锁、打开。

static NSString *const kStatePath = @"/var/mobile/Library/Preferences/com.codex.bdspoofer.launch.state.plist";
static NSString *const kBundleID = @"com.baidu.BaiduMobileInfo";

static void BDSWriteState(NSDictionary *patch) {
    NSMutableDictionary *state = [[NSDictionary dictionaryWithContentsOfFile:kStatePath] mutableCopy];
    if (![state isKindOfClass:NSMutableDictionary.class]) state = [NSMutableDictionary dictionary];
    [state addEntriesFromDictionary:patch];
    [state writeToFile:kStatePath atomically:YES];
    chmod(kStatePath.fileSystemRepresentation, 0666);
}

static NSNumber *BDSBoolCall(id obj, NSString *name) {
    if (!obj || !name.length) return nil;
    SEL sel = NSSelectorFromString(name);
    if (![obj respondsToSelector:sel]) return nil;
    NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
    if (!sig || sig.numberOfArguments != 2) return nil;
    const char *ret = sig.methodReturnType;
    if (!ret || (ret[0] != 'B' && ret[0] != 'c')) return nil;
    BOOL value = ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel);
    return @(value);
}

static NSString *BDSLockedText(id lockMgr) {
    NSNumber *locked = BDSBoolCall(lockMgr, @"isUILocked");
    if (!locked) return @"没查到";
    return locked.boolValue ? @"YES" : @"NO";
}

static void BDSLaunchBaiduOnce(BOOL *launched) {
    if (*launched) return;
    *launched = YES;
    SEL launch = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
    UIApplication *app = UIApplication.sharedApplication;
    if (![app respondsToSelector:launch]) {
        BDSWriteState(@{@"wakeOpenText": @"没开：没有打开方法"});
        return;
    }
    BOOL ok = ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(app, launch, kBundleID, NO);
    BDSWriteState(@{@"wakeOpenText": ok ? @"开了" : @"没开"});
}

static NSString *BDSProbeText(id lockMgr) {
    id cs = nil;
    SEL sel = NSSelectorFromString(@"coverSheetViewController");
    if (lockMgr && [lockMgr respondsToSelector:sel])
        cs = ((id (*)(id, SEL))objc_msgSend)(lockMgr, sel);
    NSNumber *off = BDSBoolCall(cs, @"isInScreenOffMode");
    NSString *offText = off ? (off.boolValue ? @"YES" : @"NO") : @"没查到";
    NSString *coverStyle = @"没查到";
    if ([cs isKindOfClass:UIViewController.class]) {
        UIView *v = ((UIViewController *)cs).viewIfLoaded;
        if (v) coverStyle = [NSString stringWithFormat:@"%ld", (long)v.traitCollection.userInterfaceStyle];
    }
    NSString *screenStyle = [NSString stringWithFormat:@"%ld", (long)UIScreen.mainScreen.traitCollection.userInterfaceStyle];
    return [NSString stringWithFormat:@" 屏幕关闭模式=%@ 锁屏外观=%@ 系统外观=%@", offText, coverStyle, screenStyle];
}

static NSString *BDSMethodsText(id lockMgr) {
    id cs = nil;
    SEL sel = NSSelectorFromString(@"coverSheetViewController");
    if (lockMgr && [lockMgr respondsToSelector:sel])
        cs = ((id (*)(id, SEL))objc_msgSend)(lockMgr, sel);
    if (!cs) return @"没拿到锁屏界面";
    NSMutableOrderedSet *names = [NSMutableOrderedSet orderedSet];
    for (Class cls = object_getClass(cs); cls; cls = class_getSuperclass(cls)) {
        NSString *cn = NSStringFromClass(cls);
        if ([cn hasPrefix:@"UI"] || [cn hasPrefix:@"_UI"] || [cn hasPrefix:@"NS"]) break;
        unsigned int n = 0;
        Method *list = class_copyMethodList(cls, &n);
        for (unsigned int i = 0; i < n; i++) {
            NSString *name = NSStringFromSelector(method_getName(list[i]));
            NSString *low = name.lowercaseString;
            if ([low containsString:@"screenoff"] || [low containsString:@"screenon"])
                [names addObject:[NSString stringWithFormat:@"%@ %@", cn, name]];
        }
        free(list);
    }
    return names.count ? [names.array componentsJoinedByString:@"；"] : @"没有";
}

static void BDSWakeOpen(void) {
    NSString *version = UIDevice.currentDevice.systemVersion;
    BDSWriteState(@{
        @"wakeSystemText": version.length ? [@"iOS " stringByAppendingString:version] : @"没查到",
        @"wakeLockedBeforeText": @"还不知道",
        @"wakeLockedAfterText": @"还不知道",
        @"wakeOpenText": @"还没有结果",
    });
    Class backlightCls = objc_getClass("SBBacklightController");
    Class lockCls = objc_getClass("SBLockScreenManager");
    id backlight = (backlightCls && [backlightCls respondsToSelector:@selector(sharedInstance)]) ? [backlightCls performSelector:@selector(sharedInstance)] : nil;
    id lockMgr = (lockCls && [lockCls respondsToSelector:@selector(sharedInstance)]) ? [lockCls performSelector:@selector(sharedInstance)] : nil;
    SEL turnOn = NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:");
    SEL press = NSSelectorFromString(@"_simulateLockButtonPress");
    UIApplication *spring = UIApplication.sharedApplication;
    NSNumber *screenOn = BDSBoolCall(backlight, @"screenIsOn");
    if (screenOn && !screenOn.boolValue && [spring respondsToSelector:press]) {
        ((void (*)(id, SEL))objc_msgSend)(spring, press);
    } else if (backlight && [backlight respondsToSelector:turnOn]) {
        ((void (*)(id, SEL, long long))objc_msgSend)(backlight, turnOn, 2);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SEL getter = NSSelectorFromString(@"coverSheetViewController");
        id vc = (lockMgr && [lockMgr respondsToSelector:getter]) ? ((id (*)(id, SEL))objc_msgSend)(lockMgr, getter) : nil;
        SEL setter = NSSelectorFromString(@"setInScreenOffMode:");
        if (vc && [vc respondsToSelector:setter]) ((void (*)(id, SEL, BOOL))objc_msgSend)(vc, setter, NO);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BDSWriteState(@{@"wakeLockedBeforeText": [BDSLockedText(lockMgr) stringByAppendingString:BDSProbeText(lockMgr)]});
        BDSWriteState(@{@"wakeSystemText": [@"方法：" stringByAppendingString:BDSMethodsText(lockMgr)]});
        SEL request = NSSelectorFromString(@"lockScreenViewControllerRequestsUnlock");
        SEL fallback = NSSelectorFromString(@"unlockUIFromSource:withOptions:");
        if (lockMgr && [lockMgr respondsToSelector:request]) {
            ((void (*)(id, SEL))objc_msgSend)(lockMgr, request);
        } else if (lockMgr && [lockMgr respondsToSelector:fallback]) {
            ((void (*)(id, SEL, int, id))objc_msgSend)(lockMgr, fallback, 0, nil);
        } else {
            BDSWriteState(@{@"wakeLockedAfterText": @"没查到", @"wakeOpenText": @"没开"});
            return;
        }
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
        __block BOOL launched = NO;
        __block BOOL armed = NO;
        __block void (^poll)(void) = nil;
        poll = ^{
            NSString *after = BDSLockedText(lockMgr);
            BDSWriteState(@{@"wakeLockedAfterText": after});
            if (!armed && !launched && [after isEqualToString:@"NO"]) {
                armed = YES;
                poll = nil;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    NSString *settled = BDSLockedText(lockMgr);
                    BDSWriteState(@{@"wakeLockedAfterText": settled});
                    if ([settled isEqualToString:@"NO"]) BDSLaunchBaiduOnce(&launched);
                    else if (!launched) BDSWriteState(@{@"wakeOpenText": @"没开"});
                });
                return;
            }
            if ([NSDate.date compare:deadline] != NSOrderedAscending) {
                if (!launched) BDSWriteState(@{@"wakeOpenText": @"没开"});
                poll = nil;
                return;
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
    });
}

static void BDSHookBacklight(void) {
    BDSWriteState(@{@"wakeSystemText": @"还没亮屏"});
    Class cls = objc_getClass("SBBacklightController");
    SEL sel = NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:");
    Method m = cls ? class_getInstanceMethod(cls, sel) : NULL;
    if (!m) return;
    IMP orig = method_getImplementation(m);
    IMP repl = imp_implementationWithBlock(^(id obj, long long source) {
        BDSWriteState(@{@"wakeSystemText": [NSString stringWithFormat:@"亮屏来源=%lld", source]});
        ((void (*)(id, SEL, long long))orig)(obj, sel, source);
    });
    method_setImplementation(m, repl);
}

__attribute__((constructor))
static void BDSWakeOpenLoad(void) {
    BDSHookBacklight();
    static int token = 0;
    notify_register_dispatch("com.bds.wakeopen", &token, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        BDSWakeOpen();
    });
}
