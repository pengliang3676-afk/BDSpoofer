#import <UIKit/UIKit.h>
#import <sys/stat.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>

// 只注入 SpringBoard。到点收到 com.bds.wakeopen 后点亮、解锁、打开极速，并把四项结果写给管理器。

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

static void BDSRecordScreenAndUnlock(id backlight, id lockMgr) {
    NSNumber *on = BDSBoolCall(backlight, @"screenIsOn");
    if (!on) on = BDSBoolCall(backlight, @"isScreenOn");
    NSString *screenText = on ? (on.boolValue ? @"亮" : @"没亮") : @"没查到";
    NSNumber *locked = BDSBoolCall(lockMgr, @"isUILocked");
    NSString *unlockText = locked ? (locked.boolValue ? @"没解锁" : @"已解锁") : @"没查到";
    BDSWriteState(@{@"wakeScreenText": screenText, @"wakeUnlockedText": unlockText});
}

static void BDSWakeOpen(void) {
    BDSWriteState(@{@"wakeHeardText": @"是"});
    Class backlightCls = objc_getClass("SBBacklightController");
    Class lockCls = objc_getClass("SBLockScreenManager");
    id backlight = (backlightCls && [backlightCls respondsToSelector:@selector(sharedInstance)]) ? [backlightCls performSelector:@selector(sharedInstance)] : nil;
    id lockMgr = (lockCls && [lockCls respondsToSelector:@selector(sharedInstance)]) ? [lockCls performSelector:@selector(sharedInstance)] : nil;
    SEL turnOn = NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:");
    if (backlight && [backlight respondsToSelector:turnOn]) {
        ((void (*)(id, SEL, long long))objc_msgSend)(backlight, turnOn, 0);
    } else {
        BDSWriteState(@{@"wakeScreenText": @"没亮"});
    }
    SEL unlock = NSSelectorFromString(@"unlockUIFromSource:withOptions:");
    if (lockMgr && [lockMgr respondsToSelector:unlock]) {
        ((BOOL (*)(id, SEL, int, id))objc_msgSend)(lockMgr, unlock, 0, nil);
    } else {
        BDSWriteState(@{@"wakeUnlockedText": @"没解锁"});
    }
    BDSRecordScreenAndUnlock(backlight, lockMgr);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        BDSRecordScreenAndUnlock(backlight, lockMgr);
        SEL launch = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
        UIApplication *app = UIApplication.sharedApplication;
        if (![app respondsToSelector:launch]) {
            BDSWriteState(@{@"wakeOpenText": @"失败：没有打开方法"});
            return;
        }
        BOOL ok = ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(app, launch, kBundleID, NO);
        BDSWriteState(@{@"wakeOpenText": ok ? @"成功" : @"失败"});
    });
}

__attribute__((constructor))
static void BDSWakeOpenLoad(void) {
    static int token = 0;
    notify_register_dispatch("com.bds.wakeopen", &token, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        BDSWakeOpen();
    });
}
