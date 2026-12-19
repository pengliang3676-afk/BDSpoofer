#import <UIKit/UIKit.h>
#import "../Shared/BDSLaunchState.h"
#import <dlfcn.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <signal.h>

// 只注入 SpringBoard。亮屏后等 2 秒再解锁，确认解开后再等 2 秒才打开一次极速。
// 12.20.09：关闭极速与关闭管理器均走 SpringBoard 多任务上滑式彻底清除（结束进程并移除多任务卡片），不再留后台卡片。
// 12.20.08：新增 com.bds.wakeclose，运行到时先退回桌面并结束极速，2 秒后在亮屏状态下模拟锁屏键息屏并记录「关了」。
// 12.20.07：版本号跟着管理器。亮屏与历史写入逻辑不变。
// 12.20.06：修正合入管理器包时的路径为 /var/jb/Library/MobileSubstrate/DynamicLibraries/，不顶掉 ElleKit 软链接。
// 12.20.05：合并进管理器安装包，SpringBoard 加载时写入亮屏模块就绪版本。亮屏与历史写入逻辑不变。
// 12.20.04：版本号跟着插件。亮屏与历史写入逻辑不变。
// 12.20.03：版本号跟着插件。亮屏与历史写入逻辑不变。
// 12.20.02：启动成功时同步写入历史，和管理器、后台共用状态锁。
// 12.20.01：编号改到 12 月 20 日。功能和 12.17.31 一样。
// 12.17.31：拿掉亮屏检查用的调试。不再挂系统亮屏函数，不再写检查文字，不再 0.5 秒关屏幕关闭模式。屏幕关着时仍走 _simulateLockButtonPress。
// 12.17.30：屏幕关着时改走 _simulateLockButtonPress。查不到或屏幕已亮时仍用 turnOn，来源 2。其余时序不变。
// 12.17.29：自动亮屏的来源从 0 改成 2。其余时序不变。
// 12.17.28：加载时挂住 turnOnScreenFullyWithBacklightSource:，亮屏来源写进系统版本那一行。原方法照常调用。
// 12.17.27：亮屏后 0.5 秒调用 setInScreenOffMode:NO。等 2 秒再解锁，确认解开后再等 2 秒才打开。
// 12.17.26：亮屏 2 秒后、解锁前，只读列出锁屏界面里带 screenOff / screenOn 的方法。系统版本那一行改写成方法列表。不改亮屏、解锁、打开。
// 12.17.25：亮屏 2 秒后、解锁前，只读记下屏幕关闭模式和锁屏、系统外观。不改亮屏、解锁、打开。

static NSString *const kBundleID = @"com.baidu.BaiduMobileInfo";
static NSString *const kManagerBundleID = @"com.codex.bdspoofer.cranemanager";
static NSString *const kBDSWakeModuleVersion = @"12.20.09";

static dispatch_queue_t BDSWakeStateQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("com.bds.wakeopen.state", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

// 按产生顺序保存状态，避免 SpringBoard 主线程等待其他进程释放文件锁。
static void BDSQueueWakeState(NSDate *posted, NSDictionary *patch, NSDate *openedAt) {
    dispatch_async(BDSWakeStateQueue(), ^{
        BDSWriteWakeState(posted, patch, openedAt);
    });
}

static void BDSQueueCloseState(NSDate *posted, NSDictionary *patch, NSDate *closedAt) {
    dispatch_async(BDSWakeStateQueue(), ^{
        BDSWriteCloseState(posted, patch, closedAt);
    });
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

static void BDSLaunchBaiduOnce(BOOL *launched, NSDate *posted) {
    if (*launched) return;
    *launched = YES;
    SEL launch = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
    UIApplication *app = UIApplication.sharedApplication;
    if (![app respondsToSelector:launch]) {
        BDSQueueWakeState(posted, @{@"wakeOpenText": @"没开：没有打开方法"}, nil);
        return;
    }
    BOOL ok = ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(app, launch, kBundleID, NO);
    BDSQueueWakeState(posted, @{@"wakeOpenText": ok ? @"开了" : @"没开"}, ok ? NSDate.date : nil);
}

static void BDSWakeOpen(void) {
    NSDate *posted = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath][@"wakePosted"];
    NSString *version = UIDevice.currentDevice.systemVersion;
    BDSQueueWakeState(posted, @{
        @"wakeSystemText": version.length ? [@"iOS " stringByAppendingString:version] : @"没查到",
        @"wakeLockedBeforeText": @"还不知道",
        @"wakeLockedAfterText": @"还不知道",
        @"wakeOpenText": @"还没有结果",
    }, nil);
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
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BDSQueueWakeState(posted, @{@"wakeLockedBeforeText": BDSLockedText(lockMgr)}, nil);
        SEL request = NSSelectorFromString(@"lockScreenViewControllerRequestsUnlock");
        SEL fallback = NSSelectorFromString(@"unlockUIFromSource:withOptions:");
        if (lockMgr && [lockMgr respondsToSelector:request]) {
            ((void (*)(id, SEL))objc_msgSend)(lockMgr, request);
        } else if (lockMgr && [lockMgr respondsToSelector:fallback]) {
            ((void (*)(id, SEL, int, id))objc_msgSend)(lockMgr, fallback, 0, nil);
        } else {
            BDSQueueWakeState(posted, @{@"wakeLockedAfterText": @"没查到", @"wakeOpenText": @"没开"}, nil);
            return;
        }
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
        __block BOOL launched = NO;
        __block BOOL armed = NO;
        __block void (^poll)(void) = nil;
        poll = ^{
            NSString *after = BDSLockedText(lockMgr);
            BDSQueueWakeState(posted, @{@"wakeLockedAfterText": after}, nil);
            if (!armed && !launched && [after isEqualToString:@"NO"]) {
                armed = YES;
                poll = nil;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    NSString *settled = BDSLockedText(lockMgr);
                    BDSQueueWakeState(posted, @{@"wakeLockedAfterText": settled}, nil);
                    if ([settled isEqualToString:@"NO"]) BDSLaunchBaiduOnce(&launched, posted);
                    else if (!launched) BDSQueueWakeState(posted, @{@"wakeOpenText": @"没开"}, nil);
                });
                return;
            }
            if ([NSDate.date compare:deadline] != NSOrderedAscending) {
                if (!launched) BDSQueueWakeState(posted, @{@"wakeOpenText": @"没开"}, nil);
                poll = nil;
                return;
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
        };
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), poll);
    });
}

static id BDSObjectIvar(id obj, const char *name) {
    if (!obj || !name) return nil;
    for (Class c = [obj class]; c; c = class_getSuperclass(c)) {
        Ivar iv = class_getInstanceVariable(c, name);
        if (!iv) continue;
        const char *enc = ivar_getTypeEncoding(iv);
        if (enc && enc[0] == '@') return object_getIvar(obj, iv);
        return nil;
    }
    return nil;
}

static id BDSSharedObject(const char *className) {
    Class cls = objc_getClass(className);
    if (!cls) return nil;
    SEL ifExists = NSSelectorFromString(@"sharedInstanceIfExists");
    if ([cls respondsToSelector:ifExists]) {
        id obj = ((id (*)(id, SEL))objc_msgSend)(cls, ifExists);
        if (obj) return obj;
    }
    SEL shared = NSSelectorFromString(@"sharedInstance");
    if ([cls respondsToSelector:shared]) {
        return ((id (*)(id, SEL))objc_msgSend)(cls, shared);
    }
    return nil;
}

static BOOL BDSAppLayoutMatchesBundleID(id layout, NSString *bundleID) {
    if (!layout || !bundleID.length) return NO;
    SEL containsSel = NSSelectorFromString(@"containsItemWithBundleIdentifier:");
    if ([layout respondsToSelector:containsSel]) {
        NSMethodSignature *sig = [layout methodSignatureForSelector:containsSel];
        if (sig && sig.numberOfArguments == 3 && (sig.methodReturnType[0] == 'B' || sig.methodReturnType[0] == 'c')) {
            if (((BOOL (*)(id, SEL, id))objc_msgSend)(layout, containsSel, bundleID)) return YES;
        }
    }
    SEL allItemsSel = NSSelectorFromString(@"allItems");
    if ([layout respondsToSelector:allItemsSel]) {
        id items = ((id (*)(id, SEL))objc_msgSend)(layout, allItemsSel);
        if ([items isKindOfClass:NSArray.class]) {
            SEL bidSel = NSSelectorFromString(@"bundleIdentifier");
            for (id item in (NSArray *)items) {
                if ([item respondsToSelector:bidSel]) {
                    id bid = ((id (*)(id, SEL))objc_msgSend)(item, bidSel);
                    if ([bid isKindOfClass:NSString.class] && [bid isEqualToString:bundleID]) return YES;
                }
            }
        }
    }
    return NO;
}

static void BDSRemoveBundleFromController(id ctrl, NSString *bundleID) {
    if (!ctrl || !bundleID.length) return;
    id recentModel = BDSObjectIvar(ctrl, "_recentAppLayouts");
    SEL recentsGetter = NSSelectorFromString(@"recentAppLayouts");
    SEL recentsProp = NSSelectorFromString(@"recents");

    NSMutableArray *candidates = [NSMutableArray array];
    if ([ctrl respondsToSelector:recentsGetter]) {
        id res = ((id (*)(id, SEL))objc_msgSend)(ctrl, recentsGetter);
        if ([res isKindOfClass:NSArray.class]) {
            [candidates addObjectsFromArray:(NSArray *)res];
        } else if (res && !recentModel) {
            recentModel = res;
        }
    }
    if (recentModel) {
        if ([recentModel respondsToSelector:recentsProp]) {
            id res = ((id (*)(id, SEL))objc_msgSend)(recentModel, recentsProp);
            if ([res isKindOfClass:NSArray.class]) [candidates addObjectsFromArray:(NSArray *)res];
        } else if ([recentModel respondsToSelector:recentsGetter]) {
            id res = ((id (*)(id, SEL))objc_msgSend)(recentModel, recentsGetter);
            if ([res isKindOfClass:NSArray.class]) [candidates addObjectsFromArray:(NSArray *)res];
        }
    }

    NSMutableArray *matches = [NSMutableArray array];
    for (id layout in candidates) {
        if (BDSAppLayoutMatchesBundleID(layout, bundleID) && ![matches containsObject:layout]) {
            [matches addObject:layout];
        }
    }
    if (!matches.count) return;

    SEL delReasonSel = NSSelectorFromString(@"_deleteAppLayout:forReason:");
    SEL remLayoutSel = NSSelectorFromString(@"_removeAppLayout:");
    SEL removeSel = NSSelectorFromString(@"remove:");
    SEL removeManySel = NSSelectorFromString(@"removeAppLayouts:");

    for (id layout in matches) {
        if ([ctrl respondsToSelector:delReasonSel]) {
            NSMethodSignature *sig = [ctrl methodSignatureForSelector:delReasonSel];
            if (sig && sig.numberOfArguments == 4) {
                ((void (*)(id, SEL, id, long long))objc_msgSend)(ctrl, delReasonSel, layout, 1);
            }
        } else if ([ctrl respondsToSelector:remLayoutSel]) {
            NSMethodSignature *sig = [ctrl methodSignatureForSelector:remLayoutSel];
            if (sig && sig.numberOfArguments == 3) {
                ((void (*)(id, SEL, id))objc_msgSend)(ctrl, remLayoutSel, layout);
            }
        } else if ([ctrl respondsToSelector:removeSel]) {
            NSMethodSignature *sig = [ctrl methodSignatureForSelector:removeSel];
            if (sig && sig.numberOfArguments == 3) {
                ((void (*)(id, SEL, id))objc_msgSend)(ctrl, removeSel, layout);
            }
        }
        if (recentModel) {
            if ([recentModel respondsToSelector:removeSel]) {
                NSMethodSignature *sig = [recentModel methodSignatureForSelector:removeSel];
                if (sig && sig.numberOfArguments == 3) {
                    ((void (*)(id, SEL, id))objc_msgSend)(recentModel, removeSel, layout);
                }
            } else if ([recentModel respondsToSelector:removeManySel]) {
                NSMethodSignature *sig = [recentModel methodSignatureForSelector:removeManySel];
                if (sig && sig.numberOfArguments == 3) {
                    ((void (*)(id, SEL, id))objc_msgSend)(recentModel, removeManySel, @[layout]);
                }
            }
        }
    }
}

static void BDSRemoveAppFromSwitcher(NSString *bundleID) {
    const char *classes[] = {
        "SBMainSwitcherControllerCoordinator",
        "SBMainSwitcherViewController",
        "SBAppSwitcherModel",
        NULL
    };
    for (int i = 0; classes[i]; i++) {
        BDSRemoveBundleFromController(BDSSharedObject(classes[i]), bundleID);
    }
}

static void BDSKillRemainingProcess(NSString *bundleID) {
    id fbMgr = BDSSharedObject("FBProcessManager");
    SEL procsSel = NSSelectorFromString(@"applicationProcessesForBundleIdentifier:");
    if (fbMgr && [fbMgr respondsToSelector:procsSel]) {
        NSArray *procs = ((id (*)(id, SEL, id))objc_msgSend)(fbMgr, procsSel, bundleID);
        if ([procs isKindOfClass:NSArray.class]) {
            SEL pidSel = NSSelectorFromString(@"pid");
            for (id proc in procs) {
                if ([proc respondsToSelector:pidSel]) {
                    pid_t pid = ((pid_t (*)(id, SEL))objc_msgSend)(proc, pidSel);
                    if (pid > 0) kill(pid, SIGKILL);
                }
            }
        }
    }
}

// 仿手动上滑清后台：回桌面 + 彻底终止进程 + 从 SpringBoard 多任务切换器中移除卡片（二次复扫防过渡帧残留）。
static void BDSSwipeCloseApp(NSString *bundleID) {
    if (!bundleID.length) return;
    id lockMgr = BDSSharedObject("SBLockScreenManager");
    NSNumber *locked = BDSBoolCall(lockMgr, @"isUILocked");
    if (!locked || !locked.boolValue) {
        id uiCtrl = BDSSharedObject("SBUIController");
        SEL homeSel = NSSelectorFromString(@"handleHomeButtonSinglePressUp");
        if (uiCtrl && [uiCtrl respondsToSelector:homeSel]) {
            ((void (*)(id, SEL))objc_msgSend)(uiCtrl, homeSel);
        }
    }
    void *bks = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_NOW);
    typedef void (*BKSTermFn)(CFStringRef, int, Boolean, CFStringRef);
    BKSTermFn termFn = (BKSTermFn)dlsym(bks ?: RTLD_DEFAULT, "BKSTerminateApplicationForReasonAndReportWithDescription");
    if (termFn) {
        termFn((__bridge CFStringRef)bundleID, 1, false, CFSTR("BDSSwipeClose"));
    }
    BDSRemoveAppFromSwitcher(bundleID);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BDSKillRemainingProcess(bundleID);
        BDSRemoveAppFromSwitcher(bundleID);
    });
}

static void BDSWakeClose(void) {
    NSDate *posted = [NSDictionary dictionaryWithContentsOfFile:BDSLaunchStatePath][@"closePosted"];
    if (![posted isKindOfClass:NSDate.class]) return;
    BDSSwipeCloseApp(kBundleID);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id backlight = BDSSharedObject("SBBacklightController");
        NSNumber *screenOn = BDSBoolCall(backlight, @"screenIsOn");
        UIApplication *spring = UIApplication.sharedApplication;
        SEL press = NSSelectorFromString(@"_simulateLockButtonPress");
        if ((!screenOn || screenOn.boolValue) && [spring respondsToSelector:press]) {
            ((void (*)(id, SEL))objc_msgSend)(spring, press);
        }
        BDSQueueCloseState(posted, @{@"lastCloseText": @"关了"}, NSDate.date);
    });
}

__attribute__((constructor))
static void BDSWakeOpenLoad(void) {
    static int token = 0;
    static int closeToken = 0;
    static int closeMgrToken = 0;
    dispatch_async(BDSWakeStateQueue(), ^{
        BDSWriteLaunchState(@{
            @"wakeModuleReady": @YES,
            @"wakeModuleVersion": kBDSWakeModuleVersion,
            @"wakeModuleLoadedAt": NSDate.date,
        });
    });
    notify_register_dispatch("com.bds.wakeopen", &token, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        BDSWakeOpen();
    });
    notify_register_dispatch("com.bds.wakeclose", &closeToken, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        BDSWakeClose();
    });
    notify_register_dispatch("com.bds.closemanager", &closeMgrToken, dispatch_get_main_queue(), ^(int t) {
        (void)t;
        BDSSwipeCloseApp(kManagerBundleID);
    });
}
