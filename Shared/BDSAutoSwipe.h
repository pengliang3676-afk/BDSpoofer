#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>

// ============================================================================
//  BDSAutoSwipe.h —— 百度极速版视频播放页自动上滑引擎（仅插件 M 编译）
//  --------------------------------------------------------------------------
//  架构（单线程互斥状态机 + 4 级优先级，彻底解耦防关联伪装代码）：
//    一、持久化参数读取与默认配置（重启总开关默认关，参数与子项自动记住）
//    二、轻量页面识别（结合 7.30.0 脱壳包真实类：BBAFlowVideo / BBATabBar）
//    三、拟人多帧微弧手势引擎（220–380ms 穿过 PreventCheat 观测层 + 兜底翻页）
//    四、定时返回（仅二级播放页返回，底栏根页跳过；退回首页后停 2–4s 回视频）
//    五、安全白名单弹窗关闭（播完广告 / 连续看视频立即领取 / 已解锁付费章节）
//    六、单线程互斥主循环（空闲 / 滑动中 / 返回中 / 处理弹窗中 互不打架）
//    七、左侧固定「开/停」悬浮球（红底白边「开」/ 绿底白边「停」，不缩边）
// ============================================================================

#if !BDS_MANAGER_BUILD

#pragma mark - 一、状态机与持久化参数

typedef NS_ENUM(NSInteger, BDSASPhase) {
    BDSASPhaseIdle = 0,          // 空闲巡检
    BDSASPhaseSwiping = 1,       // 正在多帧拟人滑动 + 0.45s 翻页核验
    BDSASPhaseReturning = 2,     // 正在二级页返回 → 首页停 2–4s → 切回视频
    BDSASPhaseClosingPopup = 3,  // 正在关弹窗 + 2.5s 画面冷却
    BDSASPhaseTurningPage = 4,   // 正在小说页翻页（严守正文区，避开底部广告）
};

static const NSInteger kBDSASDefaultSwipeMin = 90;
static const NSInteger kBDSASDefaultSwipeMax = 150;
static const NSInteger kBDSASDefaultBackMin  = 120;
static const NSInteger kBDSASDefaultBackMax  = 240;
static const NSInteger kBDSASDefaultNovelMin  = 5;
static const NSInteger kBDSASDefaultNovelMax  = 10;
static const NSInteger kBDSASDefaultAdStayMin = 8;
static const NSInteger kBDSASDefaultAdStayMax = 15;
static const NSInteger kBDSASMaxBackSteps     = 8;

static BOOL g_bdsASRunning = NO;         // 每次冷启动默认关，不持久化
static BDSASPhase g_bdsASPhase = BDSASPhaseIdle;
static uint64_t g_bdsASGen = 0;          // 每次启停递增，自动失效旧定时器
static NSTimeInterval g_bdsASSwipeDue = 0;
static NSTimeInterval g_bdsASBackDue = 0;
static NSTimeInterval g_bdsASNovelDue = 0;
static BOOL g_bdsASLastWasDown = NO;     // 避免连续两次偶发回滑
static BOOL g_bdsASAdCountdownNoted = NO;
static BOOL g_bdsASAdCountdownSeen = NO;
static BOOL g_bdsASAdDwellNoted = NO;
static NSTimeInterval g_bdsASAdDwellUntil = 0;
static BOOL g_bdsASSensitiveNoted = NO;
static NSTimeInterval g_bdsASPopupCoolUntil = 0;
static BOOL g_bdsASStartupEnteredVideo = NO;   // 冷启动仅自动进 1 次视频，后续不抢用户手切
static NSTimeInterval g_bdsASSplashSkipDue = 0; // 图1 始页「选择兴趣」1–3s 随机后点右上角「跳过」
static BOOL g_bdsASSplashSkipNoted = NO;
static NSTimeInterval g_bdsASHomePopupDue = 0;  // 图2 累计获得× / 图3 发送通知不允许 1–5s 随机延迟
static BOOL g_bdsASHomePopupNoted = NO;
static NSTimeInterval g_bdsASSignPopupDue = 0;  // 首页/图4视频页签到红卡随机延迟后点右上角 ×
static BOOL g_bdsASSignPopupNoted = NO;
static NSTimeInterval g_bdsASAutoEnterVideoDue = 0;
static int g_bdsASStartupVideoTries = 0;       // 点「视频」后 2.2s 复查，未切过去最多补点 3 次
static BOOL g_bdsASStartupUnloggedNoted = NO;  // 未登录态（上号/新容器）仅记录 1 次日志
static NSInteger g_bdsASConsecutiveSwipeFail = 0; // 连续列表未响应计数（满 2 次按返回脱困）
static NSInteger g_bdsASUnlockCloseTries = 0;     // 已解锁付费章节右上角 × 连续尝试计数
static NSString *g_bdsASContainerFirstDate = nil; // 当前容器首次打开日期（yyyy-MM-dd）

// 统计与日志
static uint64_t g_bdsASStatUpGesture = 0;
static uint64_t g_bdsASStatUpFallback = 0;
static uint64_t g_bdsASStatDown = 0;
static uint64_t g_bdsASStatBack = 0;
static uint64_t g_bdsASStatNovelPage = 0;
static uint64_t g_bdsASStatPopupAd = 0;
static uint64_t g_bdsASStatPopupClaim = 0;
static uint64_t g_bdsASStatPopupUnlock = 0;
static uint64_t g_bdsASStatPopupPay = 0;
static uint64_t g_bdsASStatPopupSign = 0;
static uint64_t g_bdsASStatSkip = 0;
static NSMutableArray<NSString *> *g_bdsASLogs = nil;

// 状态变更回调（供左侧悬浮球与主面板同步颜色/文字）
static void (^g_bdsASOnStateChanged)(void) = nil;
static void (^g_bdsASOnOpenParams)(void) = nil;

// 持久化读写辅助
// 运行模式：0 = 刷视频（默认），1 = 看小说（手动切换，不再自动混猜）
static NSInteger BDSASWorkMode(void)       { return cfgInt(@"autoSwipeWorkMode", 0) == 1 ? 1 : 0; }
static BOOL BDSASMoveOn(void)              { return cfgBool(@"autoSwipeMoveOn", YES); }
static BOOL BDSASDownOn(void)              { return cfgBool(@"autoSwipeDownOn", YES); }
static BOOL BDSASNovelOn(void)             { return BDSASWorkMode() == 1; }
static BOOL BDSASBackOn(void)              { return cfgBool(@"autoSwipeBackOn", YES); }
static BOOL BDSASPopupOn(void)             { return cfgBool(@"autoSwipePopupOn", YES); }
static BOOL BDSASAdSkipOn(void)            { return cfgBool(@"autoSwipeAdSkipOn", YES); }
static BOOL BDSASPopupSplashOn(void)       { return cfgBool(@"autoSwipePopupSplashOn", YES); }
static BOOL BDSASPopupHomeOn(void)         { return cfgBool(@"autoSwipePopupHomeOn", YES); }
static BOOL BDSASPopupVideoOn(void)        { return cfgBool(@"autoSwipePopupVideoOn", YES); }
static BOOL BDSASPopupNovelOn(void)        { return cfgBool(@"autoSwipePopupNovelOn", YES); }
static BOOL BDSASStartupSignCloseOn(void)  { return BDSASPopupHomeOn() || BDSASPopupVideoOn(); }
static BOOL BDSASStartupAutoVideoOn(void)  { return cfgBool(@"autoSwipeStartupAutoVideo", YES); }
static BOOL BDSASDockOn(void)              { return cfgBool(@"autoSwipeDockOn", YES); }

// 12.20.03：每个 Crane 容器独立记录首次打开日期，按日历天数计算（首启当天为第 1 天），默认第 5 天起启动停滑
static NSInteger BDSASStopAfterDay(void) {
    NSInteger d = cfgInt(@"autoSwipeStopDay", 5);
    if (d < 0) return 0;
    if (d > 365) return 365;
    return d;
}

static NSString *BDSASContainerRunDaysPath(void) {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"bds_container_run_days.plist"];
}

static NSDateFormatter *BDSASDayFormatter(void) {
    static NSDateFormatter *fmt = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        fmt = [[NSDateFormatter alloc] init];
        fmt.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        fmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        fmt.timeZone = [NSTimeZone localTimeZone];
        fmt.dateFormat = @"yyyy-MM-dd";
    });
    return fmt;
}

static NSInteger BDSASContainerRunDayCount(void) {
    @try {
        NSDateFormatter *fmt = BDSASDayFormatter();
        NSDate *now = [NSDate date];
        NSString *todayStr = [fmt stringFromDate:now];
        NSString *path = BDSASContainerRunDaysPath();
        NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:path];
        NSString *firstStr = ([dict isKindOfClass:NSDictionary.class] && [dict[@"firstOpenDate"] isKindOfClass:NSString.class])
            ? (NSString *)dict[@"firstOpenDate"] : nil;
        NSDate *firstDate = firstStr.length ? [fmt dateFromString:firstStr] : nil;
        if (!firstDate) {
            firstStr = todayStr;
            firstDate = [fmt dateFromString:todayStr];
            NSDictionary *save = @{@"firstOpenDate": firstStr ?: @""};
            [save writeToFile:path atomically:YES];
        }
        g_bdsASContainerFirstDate = firstStr;
        NSDate *todayDate = [fmt dateFromString:todayStr];
        if (!firstDate || !todayDate) return 1;
        NSCalendar *cal = fmt.calendar ?: [NSCalendar currentCalendar];
        NSDateComponents *diff = [cal components:NSCalendarUnitDay fromDate:firstDate toDate:todayDate options:0];
        NSInteger days = diff.day + 1;
        return (days < 1) ? 1 : days;
    } @catch (NSException *e) {
        (void)e;
        return 1;
    }
}

// 实时识别百度极速版账号登录态（三路只读验证，绝不误判新容器/未登录态）：
//   1. NSHTTPCookieStorage 含有效 BDUSS / BDUSS_BFESS
//   2. SAPIMainManager.sharedManager.currentLoginModel 非空且含 bduss/uid/uname
//   3. BBAAccountManager.sharedManager.isLogin == YES
static BOOL BDSASIsAccountLoggedIn(void) {
    @try {
        NSArray<NSHTTPCookie *> *cookies = NSHTTPCookieStorage.sharedHTTPCookieStorage.cookies;
        for (NSHTTPCookie *c in cookies) {
            NSString *dom = c.domain.lowercaseString ?: @"";
            if (![dom containsString:@"baidu.com"]) continue;
            if (([c.name isEqualToString:@"BDUSS"] || [c.name isEqualToString:@"BDUSS_BFESS"]) &&
                c.value.length >= 16) {
                return YES;
            }
        }
    } @catch (NSException *e) { (void)e; }

    @try {
        Class sapiCls = NSClassFromString(@"SAPIMainManager");
        if (sapiCls) {
            id mgr = nil;
            SEL sShared = NSSelectorFromString(@"sharedManager");
            SEL sDefault = NSSelectorFromString(@"defaultManager");
            if ([sapiCls respondsToSelector:sShared]) {
                mgr = ((id (*)(id, SEL))objc_msgSend)(sapiCls, sShared);
            } else if ([sapiCls respondsToSelector:sDefault]) {
                mgr = ((id (*)(id, SEL))objc_msgSend)(sapiCls, sDefault);
            }
            SEL sCur = NSSelectorFromString(@"currentLoginModel");
            if (mgr && [mgr respondsToSelector:sCur]) {
                id model = ((id (*)(id, SEL))objc_msgSend)(mgr, sCur);
                if (model) {
                    for (NSString *k in @[@"bduss", @"uid", @"uname"]) {
                        SEL sk = NSSelectorFromString(k);
                        if ([model respondsToSelector:sk]) {
                            id v = ((id (*)(id, SEL))objc_msgSend)(model, sk);
                            if ([v isKindOfClass:NSString.class] && ((NSString *)v).length > 0) return YES;
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) { (void)e; }

    @try {
        Class accCls = NSClassFromString(@"BBAAccountManager");
        if (accCls) {
            id mgr = nil;
            for (NSString *sn in @[@"sharedManager", @"sharedInstance", @"defaultManager"]) {
                SEL s = NSSelectorFromString(sn);
                if ([accCls respondsToSelector:s]) {
                    mgr = ((id (*)(id, SEL))objc_msgSend)(accCls, s);
                    if (mgr) break;
                }
            }
            SEL sLogin = NSSelectorFromString(@"isLogin");
            if (mgr && [mgr respondsToSelector:sLogin]) {
                if (((BOOL (*)(id, SEL))objc_msgSend)(mgr, sLogin)) return YES;
            }
        }
    } @catch (NSException *e) { (void)e; }

    return NO;
}

// 判断用户是否已主动切到「我的 / 任务 / 小说书架」等非首页底栏页（避免自动进视频抢操作）
static BOOL BDSASIsUserOnOtherTab(NSArray<UIViewController *> *vcs) {
    for (UIViewController *vc in vcs) {
        NSString *cn = NSStringFromClass(vc.class);
        if ([cn containsString:@"Mine"] || [cn containsString:@"Profile"] ||
            [cn containsString:@"Account"] || [cn containsString:@"UserCenter"] ||
            [cn containsString:@"Welfare"] || [cn containsString:@"TaskCenter"] ||
            [cn containsString:@"Earn"] || [cn containsString:@"Mission"] ||
            [cn containsString:@"BookShelf"] || [cn containsString:@"BookStore"] ||
            [cn containsString:@"Novel"]) {
            return YES;
        }
    }
    return NO;
}

static NSInteger BDSASDownPct(void) {
    NSInteger v = cfgInt(@"autoSwipeDownPctV2", 2);
    if (v == 10) return 10;
    if (v == 5) return 5;
    return 2;
}

static NSInteger BDSASSwipeMin(void) {
    NSInteger lo = cfgInt(@"autoSwipeMinSec", kBDSASDefaultSwipeMin);
    NSInteger hi = cfgInt(@"autoSwipeMaxSec", kBDSASDefaultSwipeMax);
    if (lo < 3 || lo > 3600 || hi < 3 || hi > 3600 || lo >= hi) return kBDSASDefaultSwipeMin;
    return lo;
}

static NSInteger BDSASSwipeMax(void) {
    NSInteger lo = cfgInt(@"autoSwipeMinSec", kBDSASDefaultSwipeMin);
    NSInteger hi = cfgInt(@"autoSwipeMaxSec", kBDSASDefaultSwipeMax);
    if (lo < 3 || lo > 3600 || hi < 3 || hi > 3600 || lo >= hi) return kBDSASDefaultSwipeMax;
    return hi;
}

static NSInteger BDSASBackMin(void) {
    NSInteger lo = cfgInt(@"autoSwipeBackMinSec", kBDSASDefaultBackMin);
    NSInteger hi = cfgInt(@"autoSwipeBackMaxSec", kBDSASDefaultBackMax);
    if (lo < 10 || lo > 7200 || hi < 10 || hi > 7200 || lo >= hi) return kBDSASDefaultBackMin;
    return lo;
}

static NSInteger BDSASBackMax(void) {
    NSInteger lo = cfgInt(@"autoSwipeBackMinSec", kBDSASDefaultBackMin);
    NSInteger hi = cfgInt(@"autoSwipeBackMaxSec", kBDSASDefaultBackMax);
    if (lo < 10 || lo > 7200 || hi < 10 || hi > 7200 || lo >= hi) return kBDSASDefaultBackMax;
    return hi;
}

static NSInteger BDSASNovelMin(void) {
    NSInteger lo = cfgInt(@"autoSwipeNovelMinSec", kBDSASDefaultNovelMin);
    NSInteger hi = cfgInt(@"autoSwipeNovelMaxSec", kBDSASDefaultNovelMax);
    if (lo < 2 || lo > 3600 || hi < 2 || hi > 3600 || lo >= hi) return kBDSASDefaultNovelMin;
    return lo;
}

static NSInteger BDSASNovelMax(void) {
    NSInteger lo = cfgInt(@"autoSwipeNovelMinSec", kBDSASDefaultNovelMin);
    NSInteger hi = cfgInt(@"autoSwipeNovelMaxSec", kBDSASDefaultNovelMax);
    if (lo < 2 || lo > 3600 || hi < 2 || hi > 3600 || lo >= hi) return kBDSASDefaultNovelMax;
    return hi;
}

static NSInteger BDSASAdStayMin(void) {
    NSInteger lo = cfgInt(@"autoSwipeAdStayMinSecV3", kBDSASDefaultAdStayMin);
    NSInteger hi = cfgInt(@"autoSwipeAdStayMaxSecV3", kBDSASDefaultAdStayMax);
    if (lo < 1 || lo > 120 || hi < 1 || hi > 120 || lo >= hi) return kBDSASDefaultAdStayMin;
    return lo;
}

static NSInteger BDSASAdStayMax(void) {
    NSInteger lo = cfgInt(@"autoSwipeAdStayMinSecV3", kBDSASDefaultAdStayMin);
    NSInteger hi = cfgInt(@"autoSwipeAdStayMaxSecV3", kBDSASDefaultAdStayMax);
    if (lo < 1 || lo > 120 || hi < 1 || hi > 120 || lo >= hi) return kBDSASDefaultAdStayMax;
    return hi;
}

static NSTimeInterval BDSASRandDelay(double lo, double hi) {
    if (hi <= lo) return lo;
    uint32_t steps = (uint32_t)((hi - lo) * 10.0);
    return lo + (double)arc4random_uniform(steps + 1) / 10.0;
}

static NSString *BDSASPhaseName(BDSASPhase phase) {
    switch (phase) {
        case BDSASPhaseIdle:         return g_bdsASRunning ? @"巡检运行中" : @"已停止";
        case BDSASPhaseSwiping:      return @"拟人滑动中";
        case BDSASPhaseReturning:    return @"返回并回视频中";
        case BDSASPhaseClosingPopup: return @"关闭弹窗冷却中";
        case BDSASPhaseTurningPage:  return @"小说翻页中";
    }
    return @"未知";
}

static void BDSASLog(NSString *msg) {
    if (!g_bdsASLogs) g_bdsASLogs = [NSMutableArray array];
    NSDateComponents *c = [[NSCalendar currentCalendar]
        components:(NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond)
          fromDate:[NSDate date]];
    NSString *line = [NSString stringWithFormat:@"%02ld:%02ld:%02ld %@",
                      (long)c.hour, (long)c.minute, (long)c.second, msg ?: @""];
    [g_bdsASLogs addObject:line];
    while (g_bdsASLogs.count > 12) [g_bdsASLogs removeObjectAtIndex:0];
}

static void BDSASResetLogs(void) {
    g_bdsASStatUpGesture = 0;
    g_bdsASStatUpFallback = 0;
    g_bdsASStatDown = 0;
    g_bdsASStatBack = 0;
    g_bdsASStatNovelPage = 0;
    g_bdsASStatPopupAd = 0;
    g_bdsASStatPopupClaim = 0;
    g_bdsASStatPopupUnlock = 0;
    g_bdsASStatPopupPay = 0;
    g_bdsASStatPopupSign = 0;
    g_bdsASStatSkip = 0;
    g_bdsASConsecutiveSwipeFail = 0;
    g_bdsASUnlockCloseTries = 0;
    [g_bdsASLogs removeAllObjects];
}

static void BDSASNotifyChanged(void) {
    if (g_bdsASOnStateChanged) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (g_bdsASOnStateChanged) g_bdsASOnStateChanged();
        });
    }
}

#pragma mark - 二、轻量页面识别（视频页 / 导航栈 / 自定义 BBATabBar）

static BOOL BDSASPanelOpen(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    return overlay && overlay.rootViewController.presentedViewController != nil;
}

static UIWindow *BDSASContentWindow(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        if (scene.activationState != UISceneActivationStateForegroundActive &&
            scene.activationState != UISceneActivationStateForegroundInactive) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w == overlay || w.hidden || w.alpha < 0.05) continue;
            if (w.windowLevel > UIWindowLevelNormal) continue;
            NSString *cn = NSStringFromClass(w.class);
            if ([cn containsString:@"Keyboard"] || [cn containsString:@"TextEffects"]) continue;
            if (w.rootViewController && w.isKeyWindow) return w;
            if (!fallback && w.rootViewController) fallback = w;
        }
    }
    return fallback;
}

static NSArray<UIWindow *> *BDSASVisibleWindows(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    NSMutableArray<UIWindow *> *list = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w == overlay || w.hidden || w.alpha < 0.05) continue;
            NSString *cn = NSStringFromClass(w.class);
            if ([cn containsString:@"Keyboard"] || [cn containsString:@"TextEffects"]) continue;
            if (!w.rootViewController && w.subviews.count == 0) continue;
            if (![list containsObject:w]) [list addObject:w];
        }
    }
    return list;
}

static BOOL BDSASKeyboardVisible(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w.hidden || w.alpha < 0.05) continue;
            NSString *cn = NSStringFromClass(w.class);
            if ([cn containsString:@"RemoteKeyboardWindow"]) {
                for (UIView *sub in w.subviews) {
                    if (!sub.hidden && sub.alpha > 0.05 && sub.bounds.size.height > 80) {
                        for (UIView *inner in sub.subviews) {
                            if (!inner.hidden && inner.bounds.size.height > 80) return YES;
                        }
                    }
                }
            }
        }
    }
    return NO;
}

static BOOL BDSASViewShown(UIView *view) {
    if (!view || !view.window) return NO;
    for (UIView *v = view; v; v = v.superview) {
        if (v.hidden || v.alpha < 0.05) return NO;
    }
    return YES;
}

static BOOL BDSASOnScreen(UIView *view, UIWindow *win) {
    if (!BDSASViewShown(view) || !win) return NO;
    CGRect box = [view convertRect:view.bounds toView:win];
    return box.size.width >= 4 && box.size.height >= 4 && CGRectIntersectsRect(box, win.bounds);
}

static NSString *BDSASViewText(UIView *view) {
    if (!view) return nil;
    NSString *text = nil;
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *l = (UILabel *)view;
        text = l.text.length ? l.text : l.attributedText.string;
    } else if ([view isKindOfClass:UIButton.class]) {
        UIButton *b = (UIButton *)view;
        text = b.currentTitle.length ? b.currentTitle : b.currentAttributedTitle.string;
    } else if ([view respondsToSelector:@selector(text)]) {
        id v = ((id (*)(id, SEL))objc_msgSend)(view, @selector(text));
        if ([v isKindOfClass:NSString.class]) text = v;
    }
    if (!text.length && [view respondsToSelector:@selector(attributedText)]) {
        id v = ((id (*)(id, SEL))objc_msgSend)(view, @selector(attributedText));
        if ([v isKindOfClass:NSAttributedString.class]) text = ((NSAttributedString *)v).string;
    }
    if (!text.length && view.accessibilityLabel.length > 0 && view.accessibilityLabel.length <= 24) {
        text = view.accessibilityLabel;
    }
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

// 遍历当前可见控制器链（兼容系统 UITabBarController 和百度自定义 BBATabBarController）
static void BDSASCollectVisibleVCs(UIViewController *vc, NSMutableArray<UIViewController *> *out, int depth) {
    if (!vc || depth > 14 || [out containsObject:vc]) return;
    [out addObject:vc];
    if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
        BDSASCollectVisibleVCs(vc.presentedViewController, out, depth + 1);
        return;
    }
    if ([vc isKindOfClass:UINavigationController.class]) {
        UIViewController *top = ((UINavigationController *)vc).topViewController;
        if (top) BDSASCollectVisibleVCs(top, out, depth + 1);
        return;
    }
    if ([vc isKindOfClass:UITabBarController.class]) {
        UIViewController *sel = ((UITabBarController *)vc).selectedViewController;
        if (sel) BDSASCollectVisibleVCs(sel, out, depth + 1);
        return;
    }
    // 百度自定义 BBATabBarController 往往也提供 selectedViewController
    if ([vc respondsToSelector:@selector(selectedViewController)]) {
        id sel = ((id (*)(id, SEL))objc_msgSend)(vc, @selector(selectedViewController));
        if ([sel isKindOfClass:UIViewController.class] && sel != vc) {
            BDSASCollectVisibleVCs((UIViewController *)sel, out, depth + 1);
            return;
        }
    }
    for (UIViewController *child in vc.childViewControllers) {
        if (!child.isViewLoaded || !BDSASViewShown(child.view)) continue;
        CGRect box = [child.view convertRect:child.view.bounds toView:child.view.window];
        if (box.size.width > 120 && box.size.height > 180) {
            BDSASCollectVisibleVCs(child, out, depth + 1);
        }
    }
}

// 敏感页面安全盾（登录 / 短信验证码 / 账号 / 实名 / 提现 / 设置）：命中时彻底静默暂停，绝不误退或点 ×
static BOOL BDSASWalkFindText(UIView *v, UIWindow *w, BOOL (^match)(NSString *text, CGRect box), UIView **outView, int depth);

static BOOL BDSASClassIsSensitivePage(NSString *name) {
    if (!name.length) return NO;
    static NSArray<NSString *> *sensitiveTokens;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sensitiveTokens = @[@"Login", @"Passport", @"SAPI", @"SMS", @"Verify",
                            @"Auth", @"Captcha", @"Register", @"Withdraw",
                            @"Setting", @"BindPhone", @"RealName", @"CashOut",
                            @"SKStoreProduct", @"AMSUIPayment", @"SKPayment"];
    });
    for (NSString *tok in sensitiveTokens) {
        if ([name localizedCaseInsensitiveContainsString:tok]) return YES;
    }
    return NO;
}

static BOOL BDSASClassIsVideoPage(NSString *name);

static BOOL BDSASHasWithdrawWebView(UIView *v, UIWindow *w, int depth) {
    if (!v || !w || depth > 48 || v.hidden || v.alpha < 0.05) return NO;
    if ([v isKindOfClass:WKWebView.class] && BDSASOnScreen(v, w)) {
        WKWebView *wv = (WKWebView *)v;
        NSString *u = [wv.URL.absoluteString lowercaseString] ?: @"";
        NSString *ttl = wv.title ?: @"";
        if ([u containsString:@"withdraw"] || [u containsString:@"cashout"] ||
            [u containsString:@"cash_out"] || [u containsString:@"tixian"] ||
            [ttl containsString:@"提现"]) {
            return YES;
        }
    }
    for (UIView *sub in v.subviews) {
        if (BDSASHasWithdrawWebView(sub, w, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSASIsSensitivePage(UIWindow *content, NSString **reasonOut) {
    if (!content.rootViewController) return NO;
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    BOOL onVideoVC = NO;
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        NSString *cn = NSStringFromClass(vc.class);
        if (BDSASClassIsSensitivePage(cn)) {
            if (reasonOut) *reasonOut = cn;
            return YES;
        }
        if (BDSASClassIsVideoPage(cn)) onVideoVC = YES;
    }
    for (UIWindow *w in BDSASVisibleWindows()) {
        if (!onVideoVC && BDSASHasWithdrawWebView(w, w, 0)) {
            if (reasonOut) *reasonOut = @"提现网页";
            return YES;
        }
        __block NSString *hitWord = nil;
        BOOL matched = BDSASWalkFindText(w, w, ^BOOL(NSString *t, CGRect box) {
            (void)box;
            if (t.length > 30) return NO;
            if ([t containsString:@"短信验证码"] || [t containsString:@"输入验证码"] ||
                [t containsString:@"手机号登录"] || [t containsString:@"一键登录"] ||
                [t containsString:@"账号密码登录"] || [t containsString:@"实名认证"] ||
                (!onVideoVC && [t containsString:@"立即提现"]) ||
                [t containsString:@"绑定银行卡"]) {
                hitWord = t;
                return YES;
            }
            return NO;
        }, NULL, 0);
        if (matched) {
            if (reasonOut) *reasonOut = hitWord ?: @"敏感页";
            return YES;
        }
    }
    return NO;
}

static BOOL BDSASClassIsVideoPage(NSString *name) {
    if (!name.length) return NO;
    // 排除明显非播放流的辅助弹窗/评论/搜索控制器
    if ([name containsString:@"Comment"] || [name containsString:@"Share"] ||
        [name containsString:@"Search"] || [name containsString:@"Setting"] ||
        [name containsString:@"Profile"] || [name containsString:@"Login"]) {
        return NO;
    }
    return [name containsString:@"BBAFlowVideo"] ||
           [name containsString:@"BDPFlowVideo"] ||
           [name containsString:@"BBAVideoFeed"] ||
           [name containsString:@"VideoFeedRoot"] ||
           [name containsString:@"VideoPageViewController"] ||
           [name containsString:@"FlowVideoLandingPage"];
}

// 查找最前层的全屏竖向分页列表（UICollectionView / UIScrollView）
static BOOL BDSASInsideWebView(UIView *view) {
    for (UIView *v = view; v; v = v.superview) {
        if ([v isKindOfClass:WKWebView.class]) return YES;
    }
    return NO;
}

static UIScrollView *BDSASFindVideoFeed(UIView *view, UIWindow *win, UIScrollView *best, int depth) {
    if (!view || !win || depth > 128 || view.hidden || view.alpha < 0.05) return best;
    CGSize screen = win.bounds.size;
    if ([view isKindOfClass:UIScrollView.class] &&
        ![view isKindOfClass:UITextView.class] &&
        !BDSASInsideWebView(view) &&
        BDSASOnScreen(view, win)) {
        UIScrollView *scroll = (UIScrollView *)view;
        CGRect box = [scroll convertRect:scroll.bounds toView:win];
        BOOL big = box.size.width >= screen.width * 0.65 && box.size.height >= screen.height * 0.45;
        NSInteger colItems = 0;
        if ([scroll isKindOfClass:UICollectionView.class]) {
            UICollectionView *col = (UICollectionView *)scroll;
            NSInteger secs = MIN(col.numberOfSections, 6);
            for (NSInteger s = 0; s < secs; s++) colItems += [col numberOfItemsInSection:s];
        }
        BOOL canScrollV = (scroll.contentSize.height > scroll.bounds.size.height + 20.0);
        BOOL isHorizontalOnly = (!canScrollV && scroll.contentSize.width > scroll.bounds.size.width + 20.0);
        // 严格排除横向切栏容器（如顶部/底栏横向分页 UIScrollView），避免抢占真正视频列表
        if (big && !isHorizontalOnly && (canScrollV || colItems > 1 || scroll.pagingEnabled)) {
            NSInteger score = 0;
            if (canScrollV) score += 12;
            if (scroll.pagingEnabled) score += 6;
            if ([scroll isKindOfClass:UICollectionView.class]) score += 4;
            if (colItems > 1) score += 4;
            if (scroll.scrollEnabled) score += 3;
            if (box.size.height >= screen.height * 0.72) score += 3;
            // 排除仅有 1 项且高度不足的伪容器
            NSInteger bestScore = -1;
            if (best) {
                NSInteger bItems = 0;
                if ([best isKindOfClass:UICollectionView.class]) {
                    UICollectionView *bc = (UICollectionView *)best;
                    NSInteger bsecs = MIN(bc.numberOfSections, 6);
                    for (NSInteger s = 0; s < bsecs; s++) bItems += [bc numberOfItemsInSection:s];
                }
                CGRect bbox = [best convertRect:best.bounds toView:win];
                bestScore = 0;
                if (best.contentSize.height > best.bounds.size.height + 20.0) bestScore += 12;
                if (best.pagingEnabled) bestScore += 6;
                if ([best isKindOfClass:UICollectionView.class]) bestScore += 4;
                if (bItems > 1) bestScore += 4;
                if (best.scrollEnabled) bestScore += 3;
                if (bbox.size.height >= screen.height * 0.72) bestScore += 3;
            }
            if (!best || score > bestScore ||
                (score == bestScore &&
                 (scroll.bounds.size.width * scroll.bounds.size.height > best.bounds.size.width * best.bounds.size.height))) {
                best = scroll;
            }
        }
    }
    for (UIView *sub in view.subviews) {
        best = BDSASFindVideoFeed(sub, win, best, depth + 1);
    }
    return best;
}

// 查找底部栏上的文字按钮（兼容百度 BBATabBarButton 与系统 UITabBar）
static UIView *BDSASFindBottomTabWithTitle(UIView *view, UIWindow *win, NSString *targetTitle, int depth) {
    if (!view || !win || depth > 32 || view.hidden || view.alpha < 0.05) return nil;
    if (BDSASOnScreen(view, win)) {
        NSString *t = BDSASViewText(view);
        if (t.length && [t isEqualToString:targetTitle]) {
            CGRect box = [view convertRect:view.bounds toView:win];
            CGSize scr = win.bounds.size;
            if (CGRectGetMidY(box) > scr.height * 0.80 &&
                box.size.width >= 8 && box.size.width <= 110 &&
                box.size.height >= 8 && box.size.height <= 64) {
                return view;
            }
        }
    }
    for (UIView *sub in view.subviews) {
        UIView *found = BDSASFindBottomTabWithTitle(sub, win, targetTitle, depth + 1);
        if (found) return found;
    }
    return nil;
}

static NSString *BDSASCurrentTopVCName(UIWindow *content) {
    if (!content.rootViewController) return @"无页面";
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    UIViewController *last = vcs.lastObject;
    return last ? NSStringFromClass(last.class) : @"无页面";
}

// 判断当前是否处于视频播放页（控制器命中视频家族，且存在全屏竖向分页列表）
static BOOL BDSASIsOnVideoPage(UIWindow *content, UIScrollView **feedOut, NSString **vcNameOut) {
    if (!content.rootViewController) {
        if (vcNameOut) *vcNameOut = @"无窗口";
        return NO;
    }
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    BOOL matchedVideoVC = NO;
    NSString *leafName = vcs.lastObject ? NSStringFromClass(vcs.lastObject.class) : @"未知";
    for (UIViewController *vc in vcs) {
        NSString *cn = NSStringFromClass(vc.class);
        if (BDSASClassIsVideoPage(cn)) {
            matchedVideoVC = YES;
            leafName = cn;
        }
    }
    if (vcNameOut) *vcNameOut = leafName;
    UIScrollView *feed = BDSASFindVideoFeed(content, content, nil, 0);
    if (feedOut) *feedOut = feed;
    if (matchedVideoVC) return YES;
    if (!feed) return NO;
    // 兜底：若底栏选中「视频」且分页列表开启 pagingEnabled
    if (feed.pagingEnabled) {
        for (UIViewController *vc in vcs) {
            if ([vc isKindOfClass:UITabBarController.class]) {
                UITabBarController *tb = (UITabBarController *)vc;
                NSString *t = [tb.tabBar.selectedItem.title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if ([t isEqualToString:@"视频"]) return YES;
            }
        }
    }
    return NO;
}

// 查找最深可见导航控制器（仅用于判断是否处于二级播放页）
static void BDSASCollectNavs(UIViewController *vc, NSMutableArray<UINavigationController *> *navs, int depth) {
    if (!vc || depth > 12 || [vc isKindOfClass:UIAlertController.class]) return;
    if ([vc isKindOfClass:UINavigationController.class]) {
        [navs addObject:(UINavigationController *)vc];
    }
    for (UIViewController *child in vc.childViewControllers) BDSASCollectNavs(child, navs, depth + 1);
    if (vc.presentedViewController) BDSASCollectNavs(vc.presentedViewController, navs, depth + 1);
}

static UINavigationController *BDSASActiveSecondaryNav(UIWindow *content) {
    if (!content.rootViewController) return nil;
    NSMutableArray<UINavigationController *> *navs = [NSMutableArray array];
    BDSASCollectNavs(content.rootViewController, navs, 0);
    UINavigationController *best = nil;
    for (UINavigationController *nav in navs) {
        if (nav.viewControllers.count < 2) continue;
        UIView *v = nav.viewIfLoaded;
        if (!BDSASViewShown(v)) continue;
        CGRect box = [v convertRect:v.bounds toView:v.window];
        if (box.size.width < content.bounds.size.width * 0.70 ||
            box.size.height < content.bounds.size.height * 0.55) continue;
        if (!best || nav.viewControllers.count >= best.viewControllers.count) best = nav;
    }
    return best;
}

#pragma mark - 三、拟人多帧微弧触控与兜底翻页引擎

static BOOL BDSASSendTouch(UITouch *touch, UIView *view, CGPoint winPoint, NSInteger phase, NSTimeInterval ts, BOOL resetPrev) {
    if (!touch || !view || !view.window) return NO;
    SEL setTs   = NSSelectorFromString(@"setTimestamp:");
    SEL setPh   = NSSelectorFromString(@"setPhase:");
    SEL setCnt  = NSSelectorFromString(@"setTapCount:");
    SEL setWin  = NSSelectorFromString(@"setWindow:");
    SEL setView = NSSelectorFromString(@"setView:");
    SEL setLoc  = NSSelectorFromString(@"_setLocationInWindow:resetPrevious:");
    SEL getEv   = NSSelectorFromString(@"_touchesEvent");
    SEL clrEv   = NSSelectorFromString(@"_clearTouches");
    SEL addEv   = NSSelectorFromString(@"_addTouch:forDelayedDelivery:");
    UIApplication *app = UIApplication.sharedApplication;
    if (![touch respondsToSelector:setLoc] || ![app respondsToSelector:getEv]) return NO;
    @try {
        ((void (*)(id, SEL, NSTimeInterval))objc_msgSend)(touch, setTs, ts);
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(touch, setPh, phase);
        ((void (*)(id, SEL, NSUInteger))objc_msgSend)(touch, setCnt, 1);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setWin, view.window);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setView, view);
        NSMethodSignature *sig = [touch methodSignatureForSelector:setLoc];
        if (!sig) return NO;
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        [inv setSelector:setLoc];
        [inv setArgument:&winPoint atIndex:2];
        BOOL r = resetPrev;
        [inv setArgument:&r atIndex:3];
        [inv invokeWithTarget:touch];

        UIEvent *ev = ((id (*)(id, SEL))objc_msgSend)(app, getEv);
        if ([ev respondsToSelector:clrEv]) ((void (*)(id, SEL))objc_msgSend)(ev, clrEv);
        if ([ev respondsToSelector:addEv]) {
            NSMethodSignature *asig = [ev methodSignatureForSelector:addEv];
            if (!asig) return NO;
            NSInvocation *ainv = [NSInvocation invocationWithMethodSignature:asig];
            [ainv setSelector:addEv];
            [ainv setArgument:&touch atIndex:2];
            BOOL delayed = NO;
            [ainv setArgument:&delayed atIndex:3];
            [ainv invokeWithTarget:ev];
        }
        [app sendEvent:ev];
        return YES;
    } @catch (NSException *e) {
        (void)e;
        return NO;
    }
}

// 单次安全点击（优先 UIControl sendActions，否则走带随机坐标微偏的单次触控，避免多机同坐标与双发连点）
static BOOL BDSASSafeSingleTap(UIView *target, UIWindow *host) {
    if (!target || !host || !BDSASOnScreen(target, host)) return NO;
    CGRect box = [target convertRect:target.bounds toView:host];
    CGFloat maxJx = MIN(4.0, box.size.width * 0.20);
    CGFloat maxJy = MIN(4.0, box.size.height * 0.20);
    CGFloat jx = (maxJx > 0.5) ? (((CGFloat)arc4random_uniform(201) / 100.0 - 1.0) * maxJx) : 0.0;
    CGFloat jy = (maxJy > 0.5) ? (((CGFloat)arc4random_uniform(201) / 100.0 - 1.0) * maxJy) : 0.0;
    CGPoint pt = CGPointMake(CGRectGetMidX(box) + jx, CGRectGetMidY(box) + jy);

    // 优先走完整拟人 UITouch（随机落点按下 → 22–55ms 间 0.5–1.5pt 手指微抖 → 48–115ms 抬起），
    // 让 UIWindow sendEvent: 看到与真人手指完全一致的触控事件链，不再直接无触摸触发按钮
    UIView *hit = [host hitTest:pt withEvent:nil] ?: target;
    if (hit.window != host) hit = target;
    UITouch *touch = [UITouch new];
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (BDSASSendTouch(touch, hit, pt, 0, now, YES)) {
        CGFloat dx = (((CGFloat)arc4random_uniform(2) == 0) ? 1.0 : -1.0) * (0.5 + (CGFloat)arc4random_uniform(101) / 100.0);
        CGFloat dy = (((CGFloat)arc4random_uniform(2) == 0) ? 1.0 : -1.0) * (0.5 + (CGFloat)arc4random_uniform(101) / 100.0);
        CGPoint movedPt = CGPointMake(pt.x + dx, pt.y + dy);
        double moveDelay = 0.022 + (double)arc4random_uniform(34) / 1000.0;  // 22–55ms
        double endDelay  = moveDelay + 0.026 + (double)arc4random_uniform(36) / 1000.0; // 总按压 48–115ms
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(moveDelay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            BDSASSendTouch(touch, hit, movedPt, 1, NSProcessInfo.processInfo.systemUptime, NO);
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(endDelay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            BDSASSendTouch(touch, hit, movedPt, 3, NSProcessInfo.processInfo.systemUptime, NO);
        });
        return YES;
    }

    // 仅当极少数特殊控件无法派发 UITouch 时才退回原生事件触发
    UIView *ctrl = target;
    for (UIView *v = target; v && v != host; v = v.superview) {
        if ([v isKindOfClass:UIControl.class]) { ctrl = v; break; }
    }
    if ([ctrl isKindOfClass:UIControl.class]) {
        UIControl *c = (UIControl *)ctrl;
        if (c.enabled && c.allTargets.count > 0) {
            [c sendActionsForControlEvents:UIControlEventTouchUpInside];
            return YES;
        }
    }
    return NO;
}

static BOOL BDSASTapWindowPoint(UIWindow *host, CGPoint pt) {
    if (!host) return NO;
    UIView *hit = [host hitTest:pt withEvent:nil];
    if (!hit || hit.window != host) return NO;
    UITouch *touch = [UITouch new];
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (!BDSASSendTouch(touch, hit, pt, 0, now, YES)) return NO;
    double moveDelay = 0.022 + (double)arc4random_uniform(34) / 1000.0;
    double endDelay = moveDelay + 0.026 + (double)arc4random_uniform(36) / 1000.0;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(moveDelay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        BDSASSendTouch(touch, hit, pt, 1, NSProcessInfo.processInfo.systemUptime, NO);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(endDelay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        BDSASSendTouch(touch, hit, pt, 3, NSProcessInfo.processInfo.systemUptime, NO);
    });
    return YES;
}

static NSIndexPath *BDSASCurrentIndexPath(UICollectionView *col) {
    NSArray<NSIndexPath *> *vis = col.indexPathsForVisibleItems;
    if (!vis.count) return nil;
    CGPoint mid = CGPointMake(CGRectGetMidX(col.bounds), CGRectGetMidY(col.bounds));
    NSIndexPath *best = nil;
    CGFloat bestD = CGFLOAT_MAX;
    for (NSIndexPath *ip in vis) {
        UICollectionViewLayoutAttributes *a = [col layoutAttributesForItemAtIndexPath:ip];
        if (!a) continue;
        CGFloat dx = CGRectGetMidX(a.frame) - mid.x;
        CGFloat dy = CGRectGetMidY(a.frame) - mid.y;
        CGFloat d = dx * dx + dy * dy;
        if (d < bestD) { bestD = d; best = ip; }
    }
    return best ?: vis.firstObject;
}

static BOOL BDSASFeedMoved(UIScrollView *feed, CGFloat beforeY, NSIndexPath *beforeIP) {
    if (!feed || !feed.window) return NO;
    if (fabs(feed.contentOffset.y - beforeY) > 28.0) return YES;
    if (beforeIP && [feed isKindOfClass:UICollectionView.class]) {
        NSIndexPath *nowIP = BDSASCurrentIndexPath((UICollectionView *)feed);
        if (nowIP && ![nowIP isEqual:beforeIP]) return YES;
    }
    return NO;
}

// 查找所有可见窗口里的视频分页列表（兼容视频页在非 keyWindow 的情况）
static UIScrollView *BDSASFindVideoFeedAcrossWindows(UIWindow *primary, UIWindow **hostWinOut) {
    UIScrollView *feed = primary ? BDSASFindVideoFeed(primary, primary, nil, 0) : nil;
    if (feed) {
        if (hostWinOut) *hostWinOut = primary;
        return feed;
    }
    for (UIWindow *w in BDSASVisibleWindows()) {
        if (w == primary) continue;
        feed = BDSASFindVideoFeed(w, w, nil, 0);
        if (feed) {
            if (hostWinOut) *hostWinOut = w;
            return feed;
        }
    }
    return nil;
}

// 尝试调用百度视频流自带翻页方法（仅在无可用 scrollView 时兜底）
static BOOL BDSASTryBaiduNextSelector(UIWindow *content, BOOL down) {
    if (!content.rootViewController || down) return NO;
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    NSArray<NSString *> *sels = @[@"scrollToNextVideo", @"scrollToNextPage", @"scrollToNextItem", @"scrollToNext"];
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        for (NSString *sn in sels) {
            SEL s = NSSelectorFromString(sn);
            if ([vc respondsToSelector:s]) {
                @try {
                    ((void (*)(id, SEL))objc_msgSend)(vc, s);
                    return YES;
                } @catch (NSException *e) { (void)e; }
            }
        }
    }
    return NO;
}

// 计算下/上一条视频的目标偏移量
static BOOL BDSASComputeTargetY(UIScrollView *feed, BOOL down, CGFloat *targetYOut, NSIndexPath **nextIPOut) {
    if (!feed || !targetYOut) return NO;
    CGFloat pageH = feed.bounds.size.height;
    if (pageH < 40.0) return NO;
    CGFloat curY = feed.contentOffset.y;
    CGFloat minY = -feed.adjustedContentInset.top;
    CGFloat maxY = MAX(minY, feed.contentSize.height - pageH + feed.adjustedContentInset.bottom);

    if ([feed isKindOfClass:UICollectionView.class]) {
        UICollectionView *col = (UICollectionView *)feed;
        NSIndexPath *cur = BDSASCurrentIndexPath(col);
        if (cur) {
            NSInteger sec = cur.section;
            NSInteger item = cur.item + (down ? -1 : 1);
            NSInteger secs = col.numberOfSections;
            if (item < 0 && sec > 0) {
                sec -= 1;
                item = [col numberOfItemsInSection:sec] - 1;
            } else if (sec >= 0 && sec < secs && item >= [col numberOfItemsInSection:sec] && sec + 1 < secs) {
                sec += 1;
                item = 0;
            }
            if (sec >= 0 && sec < secs && item >= 0 && item < [col numberOfItemsInSection:sec]) {
                NSIndexPath *nxt = [NSIndexPath indexPathForItem:item inSection:sec];
                UICollectionViewLayoutAttributes *attr = [col layoutAttributesForItemAtIndexPath:nxt];
                if (attr && fabs(attr.frame.origin.y - curY) >= 16.0) {
                    *targetYOut = MIN(MAX(attr.frame.origin.y, minY), maxY);
                    if (nextIPOut) *nextIPOut = nxt;
                    return YES;
                }
            }
        }
    }

    CGFloat step = feed.pagingEnabled ? pageH : (pageH * 0.78);
    CGFloat targetY = down ? (curY - step) : (curY + step);
    targetY = MIN(MAX(targetY, minY), maxY);
    if (fabs(targetY - curY) < 16.0) return NO;
    *targetYOut = targetY;
    return YES;
}

static BOOL BDSASHasExcludedWord(NSString *text);

static BOOL BDSASViewIsUnsafeAdButton(UIView *view) {
    for (UIView *v = view; v; v = v.superview) {
        if ([v isKindOfClass:UIControl.class]) return YES;
        NSString *t = BDSASViewText(v);
        if (t.length && BDSASHasExcludedWord(t)) return YES;
        NSString *cn = NSStringFromClass(v.class);
        if ([cn containsString:@"NADFlowVideoConvert"] ||
            [cn containsString:@"BBAFlowVideoAd"] ||
            ([cn containsString:@"Button"] && ([cn containsString:@"Ad"] || [cn containsString:@"Download"] || [cn containsString:@"Open"] || [cn containsString:@"Convert"]))) {
            return YES;
        }
        if ([v isKindOfClass:UIScrollView.class]) break;
    }
    return NO;
}

static void BDSASExecuteTimedBack(BOOL isManualTest, uint64_t gen, void (^completion)(void));
static BOOL BDSASFireCloseButton(UIView *target, UIWindow *host, NSString **howOut);

// 260ms 16 帧平滑跟手拖动 + 完整 UIScrollViewDelegate 生命周期 + 同步 PreventCheat 触控信号
static void BDSASExecuteSwipe(BOOL down, BOOL isManualTest, uint64_t gen, void (^completion)(void)) {
    UIWindow *content = BDSASContentWindow();
    UIScrollView *feed = nil;
    NSString *vcName = nil;
    BOOL onVideo = content ? BDSASIsOnVideoPage(content, &feed, &vcName) : NO;
    UIWindow *hostWin = content;
    if (!feed && content) {
        feed = BDSASFindVideoFeedAcrossWindows(content, &hostWin);
    }
    if (!content || (!isManualTest && !onVideo && !feed)) {
        g_bdsASStatSkip++;
        BDSASLog([NSString stringWithFormat:@"跳过上滑：不在视频页 [%@]", vcName ?: @"无窗口"]);
        if (completion) completion();
        return;
    }
    if (!isManualTest && !onVideo) {
        g_bdsASStatSkip++;
        BDSASLog([NSString stringWithFormat:@"跳过上滑：不在视频页 [%@]", vcName ?: @"未知"]);
        if (completion) completion();
        return;
    }
    if (!feed) {
        // 无可见 scrollView 时，尝试百度视频控制器自带翻页方法
        if (BDSASTryBaiduNextSelector(content, down)) {
            g_bdsASStatUpFallback++;
            g_bdsASConsecutiveSwipeFail = 0;
            g_bdsASLastWasDown = NO;
            BDSASLog(isManualTest ? @"试滑：控制器翻页成功" : @"上滑成功（控制器翻页）");
        } else {
            g_bdsASStatSkip++;
            BDSASLog([NSString stringWithFormat:@"跳过上滑：无分页列表 [%@]", vcName ?: BDSASCurrentTopVCName(content)]);
        }
        if (completion) completion();
        return;
    }

    // 在第 1 条视频时不做回滑，改为正常上滑
    if (down && feed.contentOffset.y <= (-feed.adjustedContentInset.top + 12.0)) {
        down = NO;
    }

    CGFloat targetY = 0;
    NSIndexPath *nextIP = nil;
    if (!BDSASComputeTargetY(feed, down, &targetY, &nextIP)) {
        if (BDSASTryBaiduNextSelector(content, down)) {
            g_bdsASStatUpFallback++;
            g_bdsASConsecutiveSwipeFail = 0;
            g_bdsASLastWasDown = NO;
            BDSASLog(isManualTest ? @"试滑：控制器翻页成功" : @"上滑成功（控制器翻页）");
        } else {
            g_bdsASStatSkip++;
            BDSASLog([NSString stringWithFormat:@"%@已到底或无法滚动 [%.0f/%.0f]",
                      isManualTest ? @"试滑跳过：" : @"跳过上滑：",
                      feed.contentOffset.y, feed.contentSize.height]);
        }
        if (completion) completion();
        return;
    }

    g_bdsASPhase = BDSASPhaseSwiping;
    CGFloat startY = feed.contentOffset.y;
    CGFloat curX = feed.contentOffset.x;
    NSIndexPath *beforeIP = [feed isKindOfClass:UICollectionView.class] ? BDSASCurrentIndexPath((UICollectionView *)feed) : nil;
    id<UIScrollViewDelegate> del = feed.delegate;

    // 同步向 PreventCheatUserActionObserveView 所在窗口发自然微弧触摸信号（拉长至 58% 稳过半屏分页线 + 末帧保留甩速，起手点严避广告按钮）
    UIWindow *touchWin = hostWin ?: content;
    CGSize scr = touchWin.bounds.size;
    CGFloat startX = scr.width * (0.42 + (CGFloat)arc4random_uniform(180) / 1000.0);
    CGFloat touchStartY = scr.height * (down ? (0.20 + (CGFloat)arc4random_uniform(50) / 1000.0)
                                             : (0.72 + (CGFloat)arc4random_uniform(60) / 1000.0));
    CGFloat touchEndY   = scr.height * (down ? (0.75 + (CGFloat)arc4random_uniform(50) / 1000.0)
                                             : (0.14 + (CGFloat)arc4random_uniform(50) / 1000.0));
    CGFloat bowDir = (arc4random_uniform(2) == 0) ? 1.0 : -1.0;
    CGFloat bowAmp = 10.0 + (CGFloat)arc4random_uniform(14);
    CGPoint startPt = CGPointMake(startX, touchStartY);
    UIView *hitView = [touchWin hitTest:startPt withEvent:nil] ?: touchWin;
    if (hitView.window != touchWin) hitView = touchWin;
    if (BDSASViewIsUnsafeAdButton(hitView)) {
        // 碰到广告按钮（如「免费下载/立即观看/一键查价/立即打开」）时移到上方安全空白区；若仍命中按钮则跳过触控只做纯滚动
        touchStartY = scr.height * 0.42;
        touchEndY   = down ? (scr.height * 0.72) : (scr.height * 0.12);
        startPt = CGPointMake(startX, touchStartY);
        hitView = [touchWin hitTest:startPt withEvent:nil];
    }
    BOOL allowTouch = (hitView && hitView.window == touchWin && !BDSASViewIsUnsafeAdButton(hitView));
    UITouch *touch = allowTouch ? [UITouch new] : nil;
    if (touch) BDSASSendTouch(touch, hitView, startPt, 0, NSProcessInfo.processInfo.systemUptime, YES);

    // 触发标准拖动开始回调（百度播放器借此暂停当前视频、准备切换）
    @try {
        if ([del respondsToSelector:@selector(scrollViewWillBeginDragging:)]) {
            [del scrollViewWillBeginDragging:feed];
        }
    } @catch (NSException *e) { (void)e; }

    NSInteger steps = 15 + (NSInteger)arc4random_uniform(5); // 15–19 帧
    double totalDur = 0.24 + (double)arc4random_uniform(100) / 1000.0; // 240–340ms
    double stepInterval = totalDur / (double)steps;

    for (NSInteger i = 1; i <= steps; i++) {
        double delay = stepInterval * (double)i;
        BOOL isLast = (i == steps);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (!feed.window || (!isManualTest && (gen != g_bdsASGen || !g_bdsASRunning))) {
                if (isLast) g_bdsASPhase = BDSASPhaseIdle;
                return;
            }
            double t = (double)i / (double)steps;
            double eased = pow(t, 1.32); // 缓入加速上甩，末帧保留真实甩速不归零，杜绝分页回弹卡半屏

            // 同步更新触控轨迹
            CGFloat arcX = bowDir * bowAmp * (CGFloat)sin(M_PI * t);
            CGPoint pt = CGPointMake(startX + arcX, touchStartY + (touchEndY - touchStartY) * (CGFloat)eased);
            if (touch) BDSASSendTouch(touch, hitView, pt, isLast ? 3 : 1, NSProcessInfo.processInfo.systemUptime, NO);

            if (!isLast) {
                CGFloat y = startY + (targetY - startY) * (CGFloat)eased;
                [feed setContentOffset:CGPointMake(curX, y) animated:NO];
                @try {
                    if ([del respondsToSelector:@selector(scrollViewDidScroll:)]) {
                        [del scrollViewDidScroll:feed];
                    }
                } @catch (NSException *e) { (void)e; }
            } else {
                // 末帧：完整触发 WillEndDragging → 精准落位 → DidScroll → DidEndDragging → DidEndDecelerating
                CGPoint finalPt = CGPointMake(curX, targetY);
                @try {
                    SEL willEnd = @selector(scrollViewWillEndDragging:withVelocity:targetContentOffset:);
                    if ([del respondsToSelector:willEnd]) {
                        CGPoint vel = CGPointMake(0, down ? -1.8 : 1.8);
                        [del scrollViewWillEndDragging:feed withVelocity:vel targetContentOffset:&finalPt];
                    }
                    CGFloat minY = -feed.adjustedContentInset.top;
                    CGFloat maxY = MAX(minY, feed.contentSize.height - feed.bounds.size.height + feed.adjustedContentInset.bottom);
                    finalPt.y = MIN(MAX(finalPt.y, minY), maxY);
                    [feed setContentOffset:finalPt animated:NO];
                    if ([del respondsToSelector:@selector(scrollViewDidScroll:)]) {
                        [del scrollViewDidScroll:feed];
                    }
                    if ([del respondsToSelector:@selector(scrollViewDidEndDragging:willDecelerate:)]) {
                        [del scrollViewDidEndDragging:feed willDecelerate:YES];
                    }
                } @catch (NSException *e) { (void)e; }

                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    // 抬手后 60ms 页边界回正校验：若被惯性拉偏 >6pt，立刻顺滑吸附到精准目标页
                    if (feed.window && fabs(feed.contentOffset.y - finalPt.y) > 6.0) {
                        [feed setContentOffset:finalPt animated:YES];
                    }
                    @try {
                        if (feed.window && [del respondsToSelector:@selector(scrollViewDidEndDecelerating:)]) {
                            [del scrollViewDidEndDecelerating:feed];
                        }
                    } @catch (NSException *e) { (void)e; }

                    // 核验是否已真正翻页；若被内部拦住则再补一次 scrollToItem
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)),
                                   dispatch_get_main_queue(), ^{
                        BOOL moved = BDSASFeedMoved(feed, startY, beforeIP);
                        if (!moved && nextIP && [feed isKindOfClass:UICollectionView.class]) {
                            [(UICollectionView *)feed scrollToItemAtIndexPath:nextIP
                                                             atScrollPosition:UICollectionViewScrollPositionCenteredVertically
                                                                     animated:YES];
                            moved = YES;
                        }
                        g_bdsASPhase = BDSASPhaseIdle;
                        if (moved) {
                            g_bdsASConsecutiveSwipeFail = 0;
                            if (down) { g_bdsASStatDown++; g_bdsASLastWasDown = YES; BDSASLog(isManualTest ? @"试滑：回滑成功" : @"回滑成功"); }
                            else      { g_bdsASStatUpGesture++; g_bdsASLastWasDown = NO; BDSASLog(isManualTest ? @"试滑：上滑成功" : @"上滑成功"); }
                        } else {
                            g_bdsASStatSkip++;
                            BDSASLog([NSString stringWithFormat:@"%@列表未响应 [%@]", isManualTest ? @"试滑失败：" : @"跳过上滑：", vcName ?: @"?"]);
                            if (!isManualTest && gen == g_bdsASGen && g_bdsASRunning) {
                                g_bdsASConsecutiveSwipeFail++;
                                if (g_bdsASConsecutiveSwipeFail >= 2) {
                                    g_bdsASConsecutiveSwipeFail = 0;
                                    g_bdsASAdDwellUntil = 0;
                                    g_bdsASAdDwellNoted = NO;
                                    g_bdsASAdCountdownSeen = NO;
                                    UIWindow *retWin = BDSASContentWindow();
                                    if (retWin && BDSASActiveSecondaryNav(retWin)) {
                                        g_bdsASBackDue = NSDate.date.timeIntervalSince1970 + BDSASRandDelay((double)BDSASBackMin(), (double)BDSASBackMax());
                                        BDSASLog(@"连续 2 次列表未响应，改为按返回脱困");
                                        BDSASExecuteTimedBack(NO, gen, nil);
                                    } else if (retWin) {
                                        UIView *backBtn = nil;
                                        BDSASWalkFindText(retWin, retWin, ^BOOL(NSString *t, CGRect box) {
                                            if (BDSASHasExcludedWord(t)) return NO;
                                            BOOL isBackWord = [t isEqualToString:@"返回"] || [t isEqualToString:@"<"] || [t isEqualToString:@"‹"];
                                            return isBackWord && CGRectGetMidX(box) < retWin.bounds.size.width * 0.25 &&
                                                   CGRectGetMidY(box) > retWin.bounds.size.height * 0.78 &&
                                                   box.size.width <= 64 && box.size.height <= 64;
                                        }, &backBtn, 0);
                                        NSString *how = nil;
                                        if (backBtn && BDSASFireCloseButton(backBtn, retWin, &how)) {
                                            g_bdsASStatBack++;
                                            BDSASLog([NSString stringWithFormat:@"连续 2 次列表未响应，已点左下返回 [%@]", how ?: @""]);
                                        } else {
                                            BDSASLog(@"连续 2 次列表未响应，已在根页无法返回");
                                        }
                                    }
                                }
                            }
                        }
                        if (completion) completion();
                    });
                });
            }
        });
    }
}

#pragma mark - 四、定时返回（仅二级播放页，返回期间冻结上滑）

static BOOL BDSASTapVideoTab(UIWindow *content) {
    if (!content) return NO;
    // 1. 优先找底栏可见「视频」标签（兼容百度 BBATabBarButton 与系统 UITabBar）
    UIView *videoLabel = BDSASFindBottomTabWithTitle(content, content, @"视频", 0);
    if (videoLabel) {
        // 检查是否属于百度 BBATabBarButton 或 UIControl
        for (UIView *v = videoLabel; v && v != content; v = v.superview) {
            NSString *cn = NSStringFromClass(v.class);
            if ([cn containsString:@"BBATabBarButton"] || [v isKindOfClass:UIControl.class]) {
                if (BDSASSafeSingleTap(v, content)) return YES;
                break;
            }
        }
        if (BDSASSafeSingleTap(videoLabel, content)) return YES;
    }
    // 2. 兜底：查根控制器是否为 TabBarController 且含「视频」Tab
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    for (UIViewController *vc in vcs) {
        if ([vc isKindOfClass:UITabBarController.class]) {
            UITabBarController *tb = (UITabBarController *)vc;
            NSArray<UITabBarItem *> *items = tb.tabBar.items;
            for (NSUInteger i = 0; i < items.count; i++) {
                NSString *t = [items[i].title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if ([t isEqualToString:@"视频"] && i < tb.viewControllers.count) {
                    tb.selectedIndex = i;
                    return YES;
                }
            }
        }
    }
    return NO;
}

static void BDSASFinishTimedBack(BOOL isManualTest, uint64_t gen, NSInteger stepsDone, void (^completion)(void)) {
    // 退回根页后停随机 2.0–4.0 秒；若落在首页（「百度」栏），自动点回「视频」
    NSTimeInterval stayHome = BDSASRandDelay(2.0, 4.0);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(stayHome * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (!isManualTest && (gen != g_bdsASGen || !g_bdsASRunning)) {
            g_bdsASPhase = BDSASPhaseIdle;
            return;
        }
        UIWindow *win = BDSASContentWindow();
        NSString *sens = nil;
        if (win && !BDSASIsSensitivePage(win, &sens)) {
            UIScrollView *dummyFeed = nil;
            NSString *dummyVC = nil;
            if (!BDSASIsOnVideoPage(win, &dummyFeed, &dummyVC)) {
                if (BDSASTapVideoTab(win)) {
                    BDSASLog([NSString stringWithFormat:@"返回完成（共 %ld 层），已点回「视频」栏", (long)stepsDone]);
                }
            } else {
                BDSASLog([NSString stringWithFormat:@"返回完成（共 %ld 层），已回到视频页", (long)stepsDone]);
            }
        }
        // 等 2 秒画面稳定后再恢复空闲；只要总开关开着，无论自动还是手动试返回都续上下一轮上滑倒计时
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            g_bdsASPhase = BDSASPhaseIdle;
            if (gen == g_bdsASGen && g_bdsASRunning && BDSASMoveOn()) {
                g_bdsASSwipeDue = NSDate.date.timeIntervalSince1970 + BDSASRandDelay((double)BDSASSwipeMin(), (double)BDSASSwipeMax());
            }
            if (completion) completion();
        });
    });
}

// 逐层连续返回：每退 1 层停 1.2–2.0s，若仍在二级/三级页继续退，直到回到带底栏的根页（上限 8 层）
static void BDSASRunBackStep(BOOL isManualTest, uint64_t gen, NSInteger stepsDone, void (^completion)(void)) {
    if (!isManualTest && (gen != g_bdsASGen || !g_bdsASRunning)) {
        g_bdsASPhase = BDSASPhaseIdle;
        return;
    }
    UIWindow *content = BDSASContentWindow();
    if (!content) {
        g_bdsASPhase = BDSASPhaseIdle;
        if (completion) completion();
        return;
    }
    // 每一步都做敏感页安全盾检查（防止误退登录/验证码页）
    NSString *sens = nil;
    if (BDSASIsSensitivePage(content, &sens)) {
        g_bdsASPhase = BDSASPhaseIdle;
        BDSASLog([NSString stringWithFormat:@"中止返回：检测到敏感页 [%@]", sens ?: @"登录"]);
        if (completion) completion();
        return;
    }

    UINavigationController *nav = BDSASActiveSecondaryNav(content);
    if (!nav) {
        if (stepsDone == 0) {
            g_bdsASPhase = BDSASPhaseIdle;
            g_bdsASStatSkip++;
            BDSASLog(isManualTest ? @"试返回：已在底栏根页（按规则跳过）" : @"跳过返回：已在底栏根页");
            if (completion) completion();
        } else {
            BDSASFinishTimedBack(isManualTest, gen, stepsDone, completion);
        }
        return;
    }

    if (stepsDone >= kBDSASMaxBackSteps) {
        BDSASLog([NSString stringWithFormat:@"返回达上限（%ld 层），停止继续返回", (long)stepsDone]);
        BDSASFinishTimedBack(isManualTest, gen, stepsDone, completion);
        return;
    }

    UIViewController *beforeTop = nav.topViewController;
    [nav popViewControllerAnimated:YES];
    BOOL popped = (nav.topViewController != beforeTop);
    if (!popped) {
        if (stepsDone == 0) {
            g_bdsASPhase = BDSASPhaseIdle;
            g_bdsASStatSkip++;
            BDSASLog(@"跳过返回：pop 未生效");
            if (completion) completion();
        } else {
            BDSASFinishTimedBack(isManualTest, gen, stepsDone, completion);
        }
        return;
    }

    NSInteger nextDone = stepsDone + 1;
    if (nextDone == 1) g_bdsASStatBack++;
    BDSASLog([NSString stringWithFormat:@"%@第 %ld 层已返回",
              isManualTest ? @"试返回：" : @"定时返回：", (long)nextDone]);

    // 停 1.2–2.0 秒再检查是否还有上一层，有则继续退，没有则收尾回视频页
    NSTimeInterval stepDelay = BDSASRandDelay(1.2, 2.0);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(stepDelay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        BDSASRunBackStep(isManualTest, gen, nextDone, completion);
    });
}

static void BDSASExecuteTimedBack(BOOL isManualTest, uint64_t gen, void (^completion)(void)) {
    UIWindow *content = BDSASContentWindow();
    if (!content) {
        g_bdsASStatSkip++;
        BDSASLog(@"跳过返回：无主窗口");
        if (completion) completion();
        return;
    }
    NSString *sens = nil;
    if (BDSASIsSensitivePage(content, &sens)) {
        g_bdsASStatSkip++;
        BDSASLog([NSString stringWithFormat:@"跳过返回：敏感页保护 [%@]", sens ?: @"登录"]);
        if (completion) completion();
        return;
    }
    if (!isManualTest) {
        UIScrollView *chkFeed = nil;
        NSString *chkVC = nil;
        if (!BDSASIsOnVideoPage(content, &chkFeed, &chkVC)) {
            g_bdsASStatSkip++;
            BDSASLog([NSString stringWithFormat:@"跳过返回：不在视频页 [%@]", chkVC ?: @"未知"]);
            if (completion) completion();
            return;
        }
    }
    if (!BDSASActiveSecondaryNav(content)) {
        g_bdsASStatSkip++;
        BDSASLog(isManualTest ? @"试返回：已在底栏根页（按规则跳过）" : @"跳过返回：已在底栏根页");
        if (completion) completion();
        return;
    }
    // 进入返回互斥态：全程冻结上滑计时
    g_bdsASConsecutiveSwipeFail = 0;
    g_bdsASPhase = BDSASPhaseReturning;
    g_bdsASSwipeDue = 0;
    BDSASRunBackStep(isManualTest, gen, 0, completion);
}

#pragma mark - 五、安全白名单弹窗关闭（3 类确认弹窗 + 严格排除词）

static BOOL BDSASHasExcludedWord(NSString *text) {
    if (!text.length) return NO;
    static NSArray<NSString *> *badWords;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        badWords = @[@"下载", @"详情", @"查看", @"重播", @"购买", @"支付", @"了解",
                     @"关注", @"点赞", @"选集", @"分享", @"收藏", @"金币", @"安装",
                     @"立即体验", @"去看看", @"免费领", @"看广告", @"打开", @"顾问", @"服务",
                     @"充值", @"买断", @"开通", @"续费", @"付款", @"微信", @"支付宝",
                     @"订阅", @"升级", @"解锁", @"会员", @"VIP", @"vip", @"¥", @"￥",
                     @"元", @"批量", @"全本", @"首充", @"去充值", @"去开通", @"领福利", @"看视频",
                     @"再看一次", @"继续看视频", @"立即打开", @"抢购", @"去京东",
                     @"立即签到", @"去签到", @"签到", @"看视频翻倍", @"看视频再领", @"立即收下", @"翻倍领取",
                     @"去阅读赚更多", @"不再提示", @"领取今日奖励", @"免费下载", @"一键查价",
                     @"立即抽奖", @"立即观看", @"立即查询", @"立即咨询", @"立即申请", @"立即预约", @"请至少选择"];
    });
    if ([text isEqualToString:@"允许"]) return YES;
    for (NSString *w in badWords) {
        if ([text containsString:w]) return YES;
    }
    return NO;
}

static BOOL BDSASWalkFindText(UIView *v, UIWindow *w, BOOL (^match)(NSString *text, CGRect box), UIView **outView, int depth) {
    if (!v || !w || depth > 64 || v.hidden || v.alpha < 0.05) return NO;
    if (BDSASOnScreen(v, w)) {
        NSString *t = BDSASViewText(v);
        if (t.length) {
            CGRect box = [v convertRect:v.bounds toView:w];
            if (match(t, box)) {
                if (outView) *outView = v;
                return YES;
            }
        }
    }
    for (UIView *sub in v.subviews) {
        if (BDSASWalkFindText(sub, w, match, outView, depth + 1)) return YES;
    }
    return NO;
}

// 单遍全屏扫描结果（每 2 秒只遍历 1 遍控件树，同时拿到敏感页/倒计时/4类弹窗/小说视图状态，省电 90%+）
@interface BDSASScreenScan : NSObject
@property(nonatomic,copy) NSString *sensitiveWord;
@property(nonatomic,assign) BOOL hasWithdrawWord;   // 「立即提现」单独记，避免视频页红包/广告误触敏感页暂停
@property(nonatomic,assign) BOOL hasAdCountdown;
@property(nonatomic,assign) BOOL hasAdFinished;
@property(nonatomic,assign) BOOL hasAdPresent;
@property(nonatomic,assign) BOOL hasVideoFeedAd;    // #19 视频信息流原生广告（独立开关控制，默认 8–15s 滑走）
@property(nonatomic,strong) UIView *adCloseBtn;
@property(nonatomic,strong) UIWindow *adCloseWin;
@property(nonatomic,assign) CGFloat adCloseArea;
@property(nonatomic,assign) BOOL hasRewardTitle;
@property(nonatomic,strong) UIView *rewardTitleView;
@property(nonatomic,strong) UIView *rewardClaimBtn;
@property(nonatomic,strong) UIView *rewardTomorrowBtn;
@property(nonatomic,strong) UIWindow *rewardWin;
@property(nonatomic,strong) UIView *unlockedTitleView;
@property(nonatomic,strong) UIWindow *unlockedWin;
@property(nonatomic,strong) UIView *novelPayOverlay;
@property(nonatomic,strong) UIWindow *novelPayOverlayWin;
@property(nonatomic,strong) UIView *novelPayLabel;
@property(nonatomic,strong) UIWindow *novelPayLabelWin;
@property(nonatomic,strong) UIView *signPopupView;
@property(nonatomic,strong) UIWindow *signPopupWin;
@property(nonatomic,strong) UIView *signLabelView;
@property(nonatomic,strong) UIWindow *signLabelWin;
// #21 分页面弹窗识别（图1 始页选择兴趣 / 图2 首页累计获得 / 图3 首页发送通知 / 图4 视频页签到红卡）
@property(nonatomic,assign) BOOL hasInterestPage;
@property(nonatomic,strong) UIView *interestSkipBtn;
@property(nonatomic,strong) UIWindow *interestSkipWin;
@property(nonatomic,strong) UIView *homeEarnCardLabel;
@property(nonatomic,strong) UIWindow *homeEarnCardWin;
@property(nonatomic,assign) BOOL hasNotifyDialogTitle;
@property(nonatomic,strong) UIView *notifyDenyBtn;
@property(nonatomic,strong) UIWindow *notifyDenyWin;
@property(nonatomic,strong) UIView *videoSignLabel;
@property(nonatomic,strong) UIWindow *videoSignWin;
@property(nonatomic,assign) BOOL hasReaderView;
@property(nonatomic,assign) BOOL hasNovelCover;     // #22 图5 小说封面/简介页识别
@end
@implementation BDSASScreenScan
@end

static BOOL BDSASClassIsNovelPayPopup(NSString *name);
static BOOL BDSASViewIsNovelAdOrBar(UIView *view);

static BOOL BDSASClassIsStartupSignPopup(NSString *name) {
    if (!name.length) return NO;
    return [name containsString:@"BDPGrowthSystemWelfareSignDialog"] ||
           [name containsString:@"BBASignDialog"] ||
           [name containsString:@"BBATipsViewTaskPopupView"] ||
           [name containsString:@"BBATipsVIewTaskPopupView"] ||
           [name containsString:@"BBAPersonalCenterTaskPopupView"] ||
           [name containsString:@"DappSigninPopup"];
}

static void BDSASScanViewTreeOnce(UIView *v, UIWindow *w, BDSASScreenScan *scan, int depth) {
    if (!v || !w || depth > 64 || v.hidden || v.alpha < 0.05) return;
    if (BDSASOnScreen(v, w)) {
        NSString *cn = NSStringFromClass(v.class);
        CGRect box = [v convertRect:v.bounds toView:w];
        CGSize scr = w.bounds.size;
        BOOL inBottomAdBar = BDSASViewIsNovelAdOrBar(v);

        // 1) 小说阅读器视图识别
        if (!scan.hasReaderView &&
            ([cn containsString:@"BDReaderHorizontalScrollView"] ||
             [cn containsString:@"BDReaderVerticalCollectionView"] ||
             [cn containsString:@"BDReaderHorizontalRenderView"] ||
             [cn containsString:@"BDReaderPageMiddleContainerView"] ||
             [cn containsString:@"BDReaderTabPageView"])) {
            scan.hasReaderView = YES;
        }

        // 2) 小说充值 / 买断 / VIP 浮层容器识别
        if (!scan.novelPayOverlay && BDSASClassIsNovelPayPopup(cn) &&
            box.size.width >= 160 && box.size.height >= 120) {
            scan.novelPayOverlay = v;
            scan.novelPayOverlayWin = w;
        }

        // 2A) 启动首页签到 / 任务福利弹窗容器识别（只点右上角或下方 ×，绝不点立即签到）
        if (!scan.signPopupView && BDSASClassIsStartupSignPopup(cn) &&
            box.size.width >= 160 && box.size.height >= 140) {
            scan.signPopupView = v;
            scan.signPopupWin = w;
        }

        // 2B) 百度 7.30.0 原生视频流广告组件类一刀通杀（#19：无论广告商怎么改按钮文案 100% 秒识别）
        if (!inBottomAdBar && !scan.hasVideoFeedAd &&
            box.size.width >= 30 && box.size.height >= 16 &&
            ([cn containsString:@"BBAFlowVideoAd"] ||
             [cn containsString:@"BBAFlowVideoAuthorAd"] ||
             [cn containsString:@"BBAFlowVideoFeedAd"] ||
             [cn containsString:@"NADFlowVideoConvert"] ||
             [cn containsString:@"BBAFeedAd"] ||
             [cn containsString:@"BBAAdVideo"] ||
             [cn containsString:@"BBADynamicAd"] ||
             [cn containsString:@"BBAFeedDynamicAd"] ||
             [cn containsString:@"BBABigPictureImmersionAdView"] ||
             [cn containsString:@"BBAPlayerAdTailFrameView"] ||
             [cn containsString:@"BBAFlowVideoFeedTailFrameView"] ||
             [cn containsString:@"NADPlayerAdTailFrameView"])) {
            scan.hasVideoFeedAd = YES;
        }

        // 2C) 百度 7.30.0 全屏插屏/激励视频/小说广告视图类直接识别
        if (!inBottomAdBar && !scan.hasAdPresent &&
            box.size.width >= scr.width * 0.50 && box.size.height >= 120 &&
            ([cn containsString:@"BBAVendorAdRewardVideo"] ||
             [cn containsString:@"NADRewardVideo"] ||
             [cn containsString:@"BNMFullScreenAd"] ||
             [cn containsString:@"BNMFullScreenVideoAd"] ||
             [cn containsString:@"BNMFullScreenPortraitVideoAd"] ||
             [cn containsString:@"BBANovelIncentiveVideo"] ||
             [cn containsString:@"BBANLegalNovelAdView"] ||
             [cn containsString:@"BNSPanelFullScreenAd"] ||
             [cn containsString:@"BNSPanelVideoAd"])) {
            scan.hasAdPresent = YES;
        }

        NSString *t = BDSASViewText(v);
        if (t.length) {
            // 3) 敏感页文字检测（登录/验证码/实名/银行卡；「立即提现」单列，视频页忽略）
            if (!scan.sensitiveWord && t.length <= 30 &&
                ([t containsString:@"短信验证码"] || [t containsString:@"输入验证码"] ||
                 [t containsString:@"手机号登录"] || [t containsString:@"一键登录"] ||
                 [t containsString:@"账号密码登录"] || [t containsString:@"实名认证"] ||
                 [t containsString:@"绑定银行卡"])) {
                scan.sensitiveWord = t;
            }
            if (!scan.hasWithdrawWord && t.length <= 30 && [t containsString:@"立即提现"]) {
                scan.hasWithdrawWord = YES;
            }

            // 3B) 图5 小说封面/简介页检测（用于小说模式下自动收起菜单并左滑进正文）
            if (!scan.hasNovelCover && t.length <= 40 &&
                CGRectGetMinY(box) >= scr.height * 0.25 && CGRectGetMaxY(box) <= scr.height * 0.85 &&
                ([t hasPrefix:@"简介："] || [t hasPrefix:@"简介:"] ||
                 [t isEqualToString:@"正在阅读"] || [t isEqualToString:@"已完结"] ||
                 [t containsString:@"万人评分"])) {
                scan.hasNovelCover = YES;
            }

            // 4) 广告倒计时 & 播完态 & 在屏标记（覆盖 7.30.0 全部广告真实文案，排除小说底部条幅）
            if (!inBottomAdBar && !scan.hasAdCountdown && t.length <= 60 &&
                ([t containsString:@"完成解锁"] || [t containsString:@"秒后可"] ||
                 [t containsString:@"秒后获得"] || [t containsString:@"秒后继续"] ||
                 [t containsString:@"秒后跳过"] || [t containsString:@"秒后翻页"] ||
                 [t containsString:@"秒后关闭"] || [t containsString:@"后可翻页"] ||
                 [t containsString:@"后可跳过"] || [t containsString:@"后可继续"] ||
                 [t containsString:@"秒后上滑"] || [t containsString:@"秒后免费看"] ||
                 [t containsString:@"秒后领奖励"] || [t containsString:@"s后自动解锁"] ||
                 [t containsString:@"秒后自动解锁"])) {
                scan.hasAdCountdown = YES;
            }
            if (!inBottomAdBar && !scan.hasAdFinished && t.length <= 28 &&
                ([t containsString:@"点击重播"] || [t containsString:@"已解锁付费章节"] ||
                 [t containsString:@"奖励已到账"] || [t containsString:@"奖励已领取"] ||
                 [t containsString:@"本集已解锁"] || [t containsString:@"已解锁全集"] ||
                 [t containsString:@"已跳过广告"])) {
                scan.hasAdFinished = YES;
            }
            if (!inBottomAdBar && !scan.hasVideoFeedAd && t.length <= 20) {
                // 视频流广告万能特征：右侧头像胶囊「查看」、整屏「广告/XX广告」标、以及各类广告转换按钮
                BOOL rightAvatarCheck = ([t isEqualToString:@"查看"] &&
                                         CGRectGetMidX(box) >= scr.width * 0.78 &&
                                         CGRectGetMidY(box) >= scr.height * 0.34 &&
                                         CGRectGetMidY(box) <= scr.height * 0.68);
                BOOL adBadge = (t.length <= 8 && ([t isEqualToString:@"广告"] || [t hasSuffix:@"广告"]) &&
                                CGRectGetMinY(box) >= scr.height * 0.05 && CGRectGetMaxY(box) <= scr.height * 0.88);
                BOOL adCTA = (([t isEqualToString:@"重播"] || [t containsString:@"点击重播"] ||
                               [t containsString:@"上滑继续观看"] || [t containsString:@"上滑看下一条"] ||
                               [t containsString:@"上滑关闭"] || [t containsString:@"立即下载"] ||
                               [t containsString:@"免费下载"] || [t containsString:@"点击下载"] ||
                               [t containsString:@"去下载"] || [t containsString:@"立即安装"] ||
                               [t containsString:@"查看详情"] || [t containsString:@"了解详情"] ||
                               [t containsString:@"了解更多"] || [t containsString:@"立即查看"] ||
                               [t containsString:@"点击查看"] || [t containsString:@"立即体验"] ||
                               [t containsString:@"立即打开"] || [t containsString:@"一键查价"] ||
                               [t containsString:@"立即抽奖"] || [t containsString:@"立即抢购"] ||
                               [t containsString:@"立即参与"] || [t containsString:@"去抢购"] ||
                               [t containsString:@"马上抢"] || [t containsString:@"去看看"] ||
                               [t containsString:@"立即观看"] || [t containsString:@"立即查询"] ||
                               [t containsString:@"点击获取"] || [t containsString:@"人已咨询"] ||
                               [t containsString:@"获取报价"] || [t containsString:@"免费咨询"] ||
                               [t containsString:@"在线咨询"] || [t containsString:@"立即咨询"] ||
                               [t containsString:@"立即申请"] || [t containsString:@"立即预约"]) &&
                              CGRectGetMinY(box) < scr.height * 0.90);
                if (rightAvatarCheck || adBadge || adCTA) {
                    scan.hasVideoFeedAd = YES;
                }
            }
            if (!inBottomAdBar && !scan.hasAdPresent && t.length <= 20) {
                if ([t containsString:@"跳过广告"] || [t containsString:@"滑动可继续阅读"]) {
                    scan.hasAdPresent = YES;
                }
            }

            // 5) 连续看视频奖励。有「立即领取」点领取；这张错失卡按钮是「明日一定来」，点卡片下面的 ×
            if (!scan.hasRewardTitle && t.length <= 24 && [t containsString:@"连续看视频奖励"]) {
                scan.hasRewardTitle = YES;
                scan.rewardTitleView = v;
                scan.rewardWin = w;
            }
            if (!scan.rewardClaimBtn && [t isEqualToString:@"立即领取"]) {
                scan.rewardClaimBtn = v;
                scan.rewardWin = w;
            }
            if (!scan.rewardTomorrowBtn && [t isEqualToString:@"明日一定来"]) {
                scan.rewardTomorrowBtn = v;
                scan.rewardWin = w;
            }

            // 6) 已解锁付费章节
            if (!scan.unlockedTitleView && t.length <= 36 && [t containsString:@"已解锁付费章节"]) {
                scan.unlockedTitleView = v;
                scan.unlockedWin = w;
            }

            // 7) 小说买断 / 充值提示文案（严避底部 22% 广告带）
            if (!scan.novelPayLabel && t.length <= 36 && CGRectGetMinY(box) <= scr.height * 0.78 &&
                ([t containsString:@"买断"] || [t containsString:@"余额不足"] ||
                 [t containsString:@"去充值"] || [t containsString:@"立即充值"] ||
                 [t containsString:@"开通会员"] || [t containsString:@"开通VIP"] ||
                 [t containsString:@"批量购买"] || [t containsString:@"自动购买下一章"] ||
                 [t containsString:@"购买本章"] || [t containsString:@"书币充值"] ||
                 [t containsString:@"首充特惠"])) {
                scan.novelPayLabel = v;
                scan.novelPayLabelWin = w;
            }

            // 7A) #21 图1 始页「选择兴趣」：绝不选任何兴趣，只定位右上角「跳过」
            if (!scan.hasInterestPage && t.length <= 24 &&
                ([t isEqualToString:@"选择兴趣"] || [t containsString:@"请至少选择1个"] ||
                 [t containsString:@"为你推荐更多精彩内容"])) {
                scan.hasInterestPage = YES;
            }
            if (!scan.interestSkipBtn && [t isEqualToString:@"跳过"] &&
                CGRectGetMidX(box) >= scr.width * 0.65 && CGRectGetMidY(box) <= scr.height * 0.16) {
                scan.interestSkipBtn = v;
                scan.interestSkipWin = w;
            }

            // 7B) #21 图2 首页「累计获得 / 去阅读赚更多」白卡（不匹配中间随机数字，只找右上角 ×）
            if (!scan.homeEarnCardLabel && t.length <= 20 &&
                CGRectGetMinY(box) >= scr.height * 0.20 && CGRectGetMaxY(box) <= scr.height * 0.80 &&
                ([t isEqualToString:@"去阅读赚更多"] || [t isEqualToString:@"累计获得"] || [t isEqualToString:@"累计收益"])) {
                scan.homeEarnCardLabel = v;
                scan.homeEarnCardWin = w;
            }

            // 7C) #21 图3 首页「“百度极速版”想发送通知」弹窗（只点「不允许」，绝不点「允许」）
            if (!scan.hasNotifyDialogTitle && t.length <= 40 &&
                ([t containsString:@"想发送通知"] || [t containsString:@"通知”包含兴趣内容"])) {
                scan.hasNotifyDialogTitle = YES;
            }
            if (!scan.notifyDenyBtn && [t isEqualToString:@"不允许"] &&
                CGRectGetMinY(box) >= scr.height * 0.35 && CGRectGetMaxY(box) <= scr.height * 0.80) {
                scan.notifyDenyBtn = v;
                scan.notifyDenyWin = w;
            }

            // 7D) #21 图4 视频页「30天领...金币 / 已连续签到 / 领取今日奖励」签到红卡（只点右上角 ×，绝不点下方领取）
            if (!scan.videoSignLabel && t.length <= 24 &&
                CGRectGetMinY(box) >= scr.height * 0.12 && CGRectGetMaxY(box) <= scr.height * 0.86 &&
                ([t isEqualToString:@"领取今日奖励"] || [t containsString:@"已连续签到"] ||
                 ([t containsString:@"30天领"] && [t containsString:@"金币"]))) {
                scan.videoSignLabel = v;
                scan.videoSignWin = w;
            }

            // 7E) 首页其他红底签到/福利弹窗文案识别（只点右上角或下方 ×，绝不点签到按钮）
            if (!scan.signLabelView && t.length <= 24 &&
                CGRectGetMinY(box) >= scr.height * 0.12 && CGRectGetMaxY(box) <= scr.height * 0.85 &&
                ([t isEqualToString:@"立即签到"] || [t containsString:@"每日签到"] ||
                 [t containsString:@"签到领金币"] || [t containsString:@"恭喜获得今日奖励"] ||
                 [t containsString:@"新人见面礼"])) {
                scan.signLabelView = v;
                scan.signLabelWin = w;
            }
        }

        // 8) 广告安全关闭按钮候选（白名单类名/文字 + 排除高危词，兼容跳过广告与挽留框放弃）
        NSString *safeT = t ?: @"";
        if (!BDSASHasExcludedWord(safeT)) {
            BOOL byClass = [cn containsString:@"AdCloseButton"] || [cn containsString:@"CommonAdClose"];
            BOOL byWord = ([safeT isEqualToString:@"关闭"] || [safeT isEqualToString:@"×"] ||
                           [safeT isEqualToString:@"✕"] || [safeT isEqualToString:@"✖"] ||
                           [safeT caseInsensitiveCompare:@"x"] == NSOrderedSame ||
                           [safeT isEqualToString:@"跳过广告"] || [safeT isEqualToString:@"跳过"] ||
                           [safeT isEqualToString:@"残忍离开"] || [safeT isEqualToString:@"坚持离开"] ||
                           [safeT isEqualToString:@"放弃"] || [safeT isEqualToString:@"放弃奖励"]);
            // 12.16.01：始页右上角「跳过」只交给选择兴趣，不记成广告关闭按钮。
            BOOL interestCornerSkip = [safeT isEqualToString:@"跳过"] &&
                CGRectGetMidX(box) >= scr.width * 0.65 && CGRectGetMidY(box) <= scr.height * 0.16;
            if ((byClass || byWord) && !interestCornerSkip) {
                CGFloat maxW = (safeT.length >= 2) ? 140.0 : (byClass ? 100.0 : 68.0);
                CGFloat maxH = byClass ? 100.0 : 68.0;
                if (box.size.width >= 12 && box.size.width <= maxW &&
                    box.size.height >= 12 && box.size.height <= maxH) {
                    CGFloat area = box.size.width * box.size.height;
                    if (!scan.adCloseBtn || area < scan.adCloseArea) {
                        scan.adCloseBtn = v;
                        scan.adCloseWin = w;
                        scan.adCloseArea = area;
                    }
                }
            }
        }
    }
    for (UIView *sub in v.subviews) {
        BDSASScanViewTreeOnce(sub, w, scan, depth + 1);
    }
}

static BDSASScreenScan *BDSASRunSinglePassScan(void) {
    BDSASScreenScan *scan = [BDSASScreenScan new];
    for (UIWindow *w in BDSASVisibleWindows()) {
        BDSASScanViewTreeOnce(w, w, scan, 0);
    }
    return scan;
}

static UIView *BDSASFindCardTopRightClose(UIView *container, UIWindow *host, BOOL allowBottomCenter);
static UIView *BDSASResolveCardContainerFromLabel(UIView *labelView, UIWindow *host);

// 规则 B：「连续看视频奖励」。有「立即领取」就点领取。错失卡没有领取，点卡片正下方的 ×，再没有才点「明日一定来」
static BOOL BDSASTryClaimContinuousVideoReward(BDSASScreenScan *scan) {
    if (!scan.hasRewardTitle || !scan.rewardWin) return NO;
    if (scan.rewardClaimBtn && BDSASSafeSingleTap(scan.rewardClaimBtn, scan.rewardWin)) {
        g_bdsASStatPopupClaim++;
        BDSASLog(@"关闭弹窗：点击「连续看视频奖励·立即领取」");
        return YES;
    }
    if (scan.rewardTitleView) {
        UIView *card = BDSASResolveCardContainerFromLabel(scan.rewardTitleView, scan.rewardWin);
        UIView *closeBtn = BDSASFindCardTopRightClose(card, scan.rewardWin, YES);
        if (closeBtn && BDSASSafeSingleTap(closeBtn, scan.rewardWin)) {
            g_bdsASStatPopupClaim++;
            BDSASLog(@"关闭弹窗：点击「连续看视频奖励」下方 ×");
            return YES;
        }
    }
    if (scan.rewardTomorrowBtn && BDSASSafeSingleTap(scan.rewardTomorrowBtn, scan.rewardWin)) {
        g_bdsASStatPopupClaim++;
        BDSASLog(@"关闭弹窗：点击「连续看视频奖励·明日一定来」");
        return YES;
    }
    return NO;
}

static BOOL BDSASInvokeControlClose(UIControl *control, NSString **detail);
static BOOL BDSASFireTapGesturesOnView(UIView *start, UIWindow *host, int maxLevels);
static BOOL BDSASDirectTouch(UIView *view, CGPoint windowPoint);
static UIControl *BDSASSmallControlFromView(UIView *view, UIWindow *host, CGFloat maxW, CGFloat maxH);

// 12.20.03：广告右上角 × / 返回按钮直接触发自身点击事件或点击手势，不再只发假触摸
static BOOL BDSASFireCloseButton(UIView *target, UIWindow *host, NSString **howOut) {
    if (!target || !host || !BDSASOnScreen(target, host)) return NO;
    UIControl *ctrl = BDSASSmallControlFromView(target, host, 120, 120);
    if (ctrl && ctrl.enabled && ctrl.allTargets.count > 0) {
        NSString *detail = nil;
        if (BDSASInvokeControlClose(ctrl, &detail)) {
            if (howOut) *howOut = detail ?: NSStringFromClass(ctrl.class);
            return YES;
        }
        [ctrl sendActionsForControlEvents:UIControlEventTouchUpInside];
        if (howOut) *howOut = [NSString stringWithFormat:@"按钮 %@", NSStringFromClass(ctrl.class)];
        return YES;
    }
    if (BDSASFireTapGesturesOnView(target, host, 5)) {
        if (howOut) *howOut = [NSString stringWithFormat:@"手势 %@", NSStringFromClass(target.class)];
        return YES;
    }
    CGRect box = [target convertRect:target.bounds toView:host];
    CGPoint mid = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
    UIView *hit = [host hitTest:mid withEvent:nil];
    if (hit && hit.window == host) {
        UIControl *hitCtrl = BDSASSmallControlFromView(hit, host, 120, 120);
        if (hitCtrl && hitCtrl.enabled && hitCtrl.allTargets.count > 0) {
            NSString *detail = nil;
            if (BDSASInvokeControlClose(hitCtrl, &detail)) {
                if (howOut) *howOut = detail ?: NSStringFromClass(hitCtrl.class);
                return YES;
            }
            [hitCtrl sendActionsForControlEvents:UIControlEventTouchUpInside];
            if (howOut) *howOut = [NSString stringWithFormat:@"按钮 %@", NSStringFromClass(hitCtrl.class)];
            return YES;
        }
        if (BDSASFireTapGesturesOnView(hit, host, 5)) {
            if (howOut) *howOut = [NSString stringWithFormat:@"手势 %@", NSStringFromClass(hit.class)];
            return YES;
        }
        if (BDSASDirectTouch(hit, mid)) {
            if (howOut) *howOut = [NSString stringWithFormat:@"直按 %@", NSStringFromClass(hit.class)];
            return YES;
        }
    }
    if (BDSASDirectTouch(target, mid)) {
        if (howOut) *howOut = [NSString stringWithFormat:@"直按 %@", NSStringFromClass(target.class)];
        return YES;
    }
    return NO;
}

// 规则 A：停留足够的广告弹窗关闭（复用单遍扫描结果，倒计时结束与自然浏览停留均在主循环完成）
static BOOL BDSASTryCloseFinishedAd(BDSASScreenScan *scan) {
    if (!scan.hasAdPresent && !scan.hasAdFinished) return NO;
    if (!scan.adCloseBtn || !scan.adCloseWin) return NO;

    CGRect box = [scan.adCloseBtn convertRect:scan.adCloseBtn.bounds toView:scan.adCloseWin];
    UIView *hit = [scan.adCloseWin hitTest:CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box)) withEvent:nil] ?: scan.adCloseBtn;
    if (BDSASHasExcludedWord(BDSASViewText(hit) ?: @"")) return NO;

    NSString *how = nil;
    if (BDSASFireCloseButton(scan.adCloseBtn, scan.adCloseWin, &how)) {
        g_bdsASStatPopupAd++;
        g_bdsASAdDwellUntil = 0;
        g_bdsASAdDwellNoted = NO;
        g_bdsASAdCountdownSeen = NO;
        BDSASLog([NSString stringWithFormat:@"关闭弹窗：停留后关闭广告 [%@]", how ?: @""]);
        return YES;
    }
    return NO;
}

// 规则 C：「已解锁付费章节」优先直接触发右上角 × 的点击动作/手势，连续 2 次未关掉再走返回/系统 pop
static BOOL BDSASTryCloseUnlockedChapter(BDSASScreenScan *scan) {
    UIView *titleView = scan.unlockedTitleView;
    UIWindow *host = scan.unlockedWin;
    if (!titleView || !host) return NO;
    if (scan.adCloseBtn && scan.adCloseWin == host) return NO; // 有 × 时优先走规则 A

    CGRect tBox = [titleView convertRect:titleView.bounds toView:host];
    // 1) 同行右侧顶部 ×（优先近层兄弟，找不到再兜底扫整个窗口右上角小按钮）
    __block UIView *chevron = nil;
    __block CGFloat bestX = -1;
    UIView *parent = titleView.superview;
    for (int lvl = 0; lvl < 5 && parent && !chevron; lvl++, parent = parent.superview) {
        for (UIView *sub in parent.subviews) {
            if (sub == titleView || !BDSASOnScreen(sub, host)) continue;
            NSString *t = BDSASViewText(sub) ?: @"";
            if (BDSASHasExcludedWord(t) || [t containsString:@"已解锁"]) continue;
            CGRect b = [sub convertRect:sub.bounds toView:host];
            if (b.size.width >= 12 && b.size.width <= 60 &&
                b.size.height >= 12 && b.size.height <= 60 &&
                fabs(CGRectGetMidY(b) - CGRectGetMidY(tBox)) <= 36 &&
                CGRectGetMidX(b) > CGRectGetMaxX(tBox) + 6 &&
                CGRectGetMidY(b) < host.bounds.size.height * 0.22 &&
                CGRectGetMidX(b) > bestX) {
                bestX = CGRectGetMidX(b);
                chevron = sub;
            }
        }
    }
    if (!chevron) {
        CGSize scr = host.bounds.size;
        __block NSInteger bestScore = 0;
        void (^__block scanCorner)(UIView *, int) = ^(UIView *v, int depth) {
            if (!v || depth > 18 || v.hidden || v.alpha < 0.05) return;
            if (v != titleView && BDSASOnScreen(v, host)) {
                NSString *t = BDSASViewText(v) ?: @"";
                if (!BDSASHasExcludedWord(t) && ![t containsString:@"已解锁"] && t.length <= 4) {
                    CGRect b = [v convertRect:v.bounds toView:host];
                    if (b.size.width >= 12 && b.size.width <= 60 &&
                        b.size.height >= 12 && b.size.height <= 60 &&
                        CGRectGetMidX(b) >= scr.width * 0.76 &&
                        CGRectGetMidY(b) <= scr.height * 0.18) {
                        NSString *cn = [NSStringFromClass(v.class) lowercaseString];
                        NSInteger score = 10;
                        if ([v isKindOfClass:UIControl.class]) score += 30;
                        if (v.gestureRecognizers.count > 0) score += 20;
                        if ([cn containsString:@"close"] || [cn containsString:@"dismiss"] || [cn containsString:@"skip"]) score += 40;
                        if ([t isEqualToString:@"×"] || [t isEqualToString:@"✕"] || [t isEqualToString:@"关闭"]) score += 40;
                        if (score > bestScore || (score == bestScore && CGRectGetMidX(b) > bestX)) {
                            bestScore = score;
                            bestX = CGRectGetMidX(b);
                            chevron = v;
                        }
                    }
                }
            }
            for (UIView *sub in v.subviews) scanCorner(sub, depth + 1);
        };
        scanCorner(host, 0);
    }
    if (chevron && g_bdsASUnlockCloseTries < 2) {
        NSString *how = nil;
        if (BDSASFireCloseButton(chevron, host, &how)) {
            g_bdsASUnlockCloseTries++;
            g_bdsASStatPopupUnlock++;
            BDSASLog([NSString stringWithFormat:@"关闭弹窗：已解锁付费章节（右上角 × %@）", how ?: @""]);
            return YES;
        }
    }

    // 2) 左下角返回按钮
    UIView *backBtn = nil;
    BDSASWalkFindText(host, host, ^BOOL(NSString *t, CGRect box) {
        if (BDSASHasExcludedWord(t)) return NO;
        BOOL isBackWord = [t isEqualToString:@"返回"] || [t isEqualToString:@"<"] || [t isEqualToString:@"‹"];
        return isBackWord && CGRectGetMidX(box) < host.bounds.size.width * 0.25 &&
               CGRectGetMidY(box) > host.bounds.size.height * 0.65 &&
               box.size.width <= 64 && box.size.height <= 64;
    }, &backBtn, 0);
    NSString *backHow = nil;
    if (backBtn && BDSASFireCloseButton(backBtn, host, &backHow)) {
        g_bdsASUnlockCloseTries = 0;
        g_bdsASStatPopupUnlock++;
        BDSASLog([NSString stringWithFormat:@"关闭弹窗：已解锁付费章节（左下返回 %@）", backHow ?: @""]);
        return YES;
    }

    // 3) 系统 pop 兜底
    UINavigationController *nav = BDSASActiveSecondaryNav(host);
    if (nav) {
        [nav popViewControllerAnimated:YES];
        g_bdsASUnlockCloseTries = 0;
        g_bdsASStatPopupUnlock++;
        BDSASLog(@"关闭弹窗：已解锁付费章节（系统返回）");
        return YES;
    }
    return NO;
}

#pragma mark - 五B、小说阅读页识别、严避广告区翻页与充值/买断弹窗自动关闭

// 判定视图及其祖先链是否属于小说底部广告栏、浮层广告或阅读菜单栏（绝不触碰）
static BOOL BDSASViewIsNovelAdOrBar(UIView *view) {
    for (UIView *v = view; v; v = v.superview) {
        NSString *cn = NSStringFromClass(v.class);
        if ([cn containsString:@"BottomBar"] || [cn containsString:@"FloatAd"] ||
            [cn containsString:@"AdView"] || [cn containsString:@"Banner"] ||
            [cn containsString:@"AdPic"] || [cn containsString:@"AdVideo"] ||
            [cn containsString:@"AdThreePic"] || [cn containsString:@"MenuBar"] ||
            [cn containsString:@"OperatingPanel"] || [cn containsString:@"Caliper"] ||
            [cn containsString:@"NewTopOperation"] || [cn containsString:@"FontAdjust"] ||
            [cn containsString:@"MorePanel"] || [cn containsString:@"IncentiveTask"] ||
            [cn containsString:@"AudioService"] || [cn containsString:@"BottomPlayer"]) {
            return YES;
        }
    }
    return NO;
}

static BOOL BDSASClassIsNovelReaderPage(NSString *name) {
    if (!name.length) return NO;
    // 排除书架 / 书城 / 搜索 / 目录 / 设置 / 账户 / 详情 / 下载等非正文阅读页
    static NSArray<NSString *> *excludeTokens;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        excludeTokens = @[@"NovelHome", @"BookShelf", @"BookStore", @"Search", @"Account",
                          @"Catalog", @"Download", @"Setting", @"Detail", @"EditGroup",
                          @"Sift", @"AddShelf", @"SecondBar", @"LiteFeed", @"LiteHome",
                          @"PersonalCenter", @"BuyView", @"BuySub", @"Charge", @"Recharge",
                          @"VipPanel", @"Popup", @"Welfare", @"Audio", @"Login", @"Share"];
    });
    for (NSString *ex in excludeTokens) {
        if ([name localizedCaseInsensitiveContainsString:ex]) return NO;
    }
    return [name containsString:@"BDReaderController"] ||
           [name containsString:@"BBANLegalReaderController"] ||
           [name containsString:@"BBANLocalReaderController"] ||
           [name containsString:@"BNMHijackReaderController"] ||
           [name containsString:@"BDReaderPageController"] ||
           [name containsString:@"BDReaderSimulationPageController"] ||
           [name containsString:@"BBANovelPageViewController"] ||
           [name containsString:@"BBANovelRootViewController"] ||
           [name containsString:@"BBANovelViewController"] ||
           [name containsString:@"BBANovelUIViewController"] ||
           ([name containsString:@"Reader"] && [name hasSuffix:@"Controller"] && ![name containsString:@"Web"]);
}

// 递归查找小说阅读器内的真实滚动容器（严格跳过底部广告条/菜单/弹窗，保留横向与竖向两种阅读模式）
static UIScrollView *BDSASFindNovelScrollView(UIView *v, UIWindow *w, BOOL *isHorizontalOut, int depth) {
    if (!v || !w || depth > 96 || v.hidden || v.alpha < 0.05) return nil;
    if (BDSASViewIsNovelAdOrBar(v)) return nil;
    NSString *cn = NSStringFromClass(v.class);
    UIScrollView *best = nil;
    BOOL bestHoriz = YES;
    if ([v isKindOfClass:UIScrollView.class] && BDSASOnScreen(v, w)) {
        UIScrollView *sv = (UIScrollView *)v;
        CGRect box = [sv convertRect:sv.bounds toView:w];
        if (sv.scrollEnabled &&
            box.size.width >= w.bounds.size.width * 0.72 &&
            box.size.height >= w.bounds.size.height * 0.45 &&
            CGRectGetMinY(box) < w.bounds.size.height * 0.35) {
            BOOL isKnownHoriz = [cn containsString:@"BDReaderHorizontalScrollView"];
            BOOL isKnownVert  = [cn containsString:@"BDReaderVerticalCollectionView"];
            BOOL canH = sv.contentSize.width > sv.bounds.size.width + 20.0;
            BOOL canV = sv.contentSize.height > sv.bounds.size.height + 20.0;
            if (isKnownHoriz) {
                if (isHorizontalOut) *isHorizontalOut = YES;
                return sv;
            }
            if (isKnownVert) {
                if (isHorizontalOut) *isHorizontalOut = NO;
                return sv;
            }
            if (canH && sv.pagingEnabled) {
                best = sv;
                bestHoriz = YES;
            } else if (canV && !canH) {
                best = sv;
                bestHoriz = NO;
            }
        }
    }
    for (UIView *sub in v.subviews) {
        BOOL subHoriz = YES;
        UIScrollView *cand = BDSASFindNovelScrollView(sub, w, &subHoriz, depth + 1);
        if (cand) {
            NSString *ccn = NSStringFromClass(cand.class);
            if ([ccn containsString:@"BDReaderHorizontalScrollView"] ||
                [ccn containsString:@"BDReaderVerticalCollectionView"]) {
                if (isHorizontalOut) *isHorizontalOut = subHoriz;
                return cand;
            }
            if (!best || (cand.pagingEnabled && !best.pagingEnabled)) {
                best = cand;
                bestHoriz = subHoriz;
            }
        }
    }
    if (best && isHorizontalOut) *isHorizontalOut = bestHoriz;
    return best;
}

static BOOL BDSASViewTreeHasReaderView(UIView *v, UIWindow *w, int depth) {
    if (!v || !w || depth > 64 || v.hidden || v.alpha < 0.05) return NO;
    NSString *cn = NSStringFromClass(v.class);
    if ([cn containsString:@"BDReaderHorizontalScrollView"] ||
        [cn containsString:@"BDReaderVerticalCollectionView"] ||
        [cn containsString:@"BDReaderHorizontalRenderView"] ||
        [cn containsString:@"BDReaderPageMiddleContainerView"] ||
        [cn containsString:@"BDReaderTabPageView"]) {
        return BDSASOnScreen(v, w);
    }
    for (UIView *sub in v.subviews) {
        if (BDSASViewTreeHasReaderView(sub, w, depth + 1)) return YES;
    }
    return NO;
}

// 小说阅读菜单/目录/字体设置条是否正在展开（展开时暂停翻页，不抢用户操作）
static BOOL BDSASIsNovelMenuOpenInView(UIView *v, UIWindow *w, int depth) {
    if (!v || !w || depth > 48 || v.hidden || v.alpha < 0.05) return NO;
    NSString *cn = NSStringFromClass(v.class);
    if ([cn containsString:@"BDReaderMenuBar"] ||
        [cn containsString:@"BBANovelReaderOperatingPanel"] ||
        [cn containsString:@"BDReaderNewTopOperationView"] ||
        [cn containsString:@"BDReaderFontAdjustView"] ||
        [cn containsString:@"BDNovelReaderMorePanel"] ||
        [cn containsString:@"BDReaderCatalogue"]) {
        CGRect box = [v convertRect:v.bounds toView:w];
        if (box.size.width >= 60 && box.size.height >= 36 && CGRectIntersectsRect(box, w.bounds)) {
            return YES;
        }
    }
    for (UIView *sub in v.subviews) {
        if (BDSASIsNovelMenuOpenInView(sub, w, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSASIsOnNovelPage(UIWindow *content, UIScrollView **scrollOut, BOOL *isHorizOut, NSString **vcNameOut) {
    if (!content.rootViewController) return NO;
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    BOOL matchedReaderVC = NO;
    NSString *matchedName = nil;
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        NSString *cn = NSStringFromClass(vc.class);
        if (BDSASClassIsNovelReaderPage(cn)) {
            matchedReaderVC = YES;
            matchedName = cn;
            break;
        }
    }
    if (!matchedReaderVC && BDSASViewTreeHasReaderView(content, content, 0)) {
        matchedReaderVC = YES;
        matchedName = BDSASCurrentTopVCName(content);
    }
    if (vcNameOut) *vcNameOut = matchedName ?: BDSASCurrentTopVCName(content);
    if (!matchedReaderVC) return NO;

    BOOL horiz = YES;
    UIScrollView *sv = BDSASFindNovelScrollView(content, content, &horiz, 0);
    if (scrollOut) *scrollOut = sv;
    if (isHorizOut) *isHorizOut = horiz;
    return YES;
}

// 尝试调用百度小说阅读器原生的下一页方法（仿真/覆盖/UIPageViewController 模式）
static BOOL BDSASTryNovelNativeNextPage(UIWindow *content) {
    if (!content.rootViewController) return NO;
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);

    // 1) 优先尝试百度阅读器自带的翻下一页选择器（同时探测 VC 本身及其 readerController/pageController 子引擎）
    SEL animSel = NSSelectorFromString(@"goToNextPageAnimation:");
    NSArray<NSString *> *noArgSels = @[@"goToNextPage", @"gotoNextPage", @"autoNextPage", @"nextPage"];
    NSArray<NSString *> *subPropSels = @[@"pageController", @"currentPageController", @"readerController", @"currentReaderController"];
    NSMutableArray *targets = [NSMutableArray array];
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        NSString *cn = NSStringFromClass(vc.class);
        if (![cn containsString:@"Reader"] && ![cn containsString:@"Novel"]) continue;
        [targets addObject:vc];
        for (NSString *pn in subPropSels) {
            SEL ps = NSSelectorFromString(pn);
            if ([vc respondsToSelector:ps]) {
                @try {
                    id sub = ((id (*)(id, SEL))objc_msgSend)(vc, ps);
                    if (sub && ![targets containsObject:sub]) [targets addObject:sub];
                } @catch (NSException *e) { (void)e; }
            }
        }
    }
    for (id obj in targets) {
        if ([obj respondsToSelector:animSel]) {
            @try {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(obj, animSel, YES);
                return YES;
            } @catch (NSException *e) { (void)e; }
        }
        for (NSString *sn in noArgSels) {
            SEL s = NSSelectorFromString(sn);
            if ([obj respondsToSelector:s]) {
                @try {
                    ((void (*)(id, SEL))objc_msgSend)(obj, s);
                    return YES;
                } @catch (NSException *e) { (void)e; }
            }
        }
    }

    // 2) 兼容 UIPageViewController 标准前进翻页
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        if ([vc isKindOfClass:UIPageViewController.class]) {
            UIPageViewController *pvc = (UIPageViewController *)vc;
            UIViewController *cur = pvc.viewControllers.firstObject;
            if (cur && [pvc.dataSource respondsToSelector:@selector(pageViewController:viewControllerAfterViewController:)]) {
                @try {
                    UIViewController *nxt = [pvc.dataSource pageViewController:pvc viewControllerAfterViewController:cur];
                    if (nxt) {
                        [pvc setViewControllers:@[nxt]
                                      direction:UIPageViewControllerNavigationDirectionForward
                                       animated:YES
                                     completion:^(BOOL finished) {
                            if (finished && [pvc.delegate respondsToSelector:@selector(pageViewController:didFinishAnimating:previousViewControllers:transitionCompleted:)]) {
                                [pvc.delegate pageViewController:pvc
                                              didFinishAnimating:YES
                                         previousViewControllers:@[cur]
                                             transitionCompleted:YES];
                            }
                        }];
                        return YES;
                    }
                } @catch (NSException *e) { (void)e; }
            }
        }
    }
    return NO;
}

// 执行 1 次安全小说翻页（严守正文带 Y=16%–66%，绝不触碰底部 30% 广告栏）
static void BDSASExecuteNovelPageTurn(BOOL isManualTest, uint64_t gen, void (^completion)(void)) {
    UIWindow *content = BDSASContentWindow();
    UIScrollView *readerScroll = nil;
    BOOL isHoriz = YES;
    NSString *vcName = nil;
    BOOL onNovel = content ? BDSASIsOnNovelPage(content, &readerScroll, &isHoriz, &vcName) : NO;
    if (!content || (!isManualTest && !onNovel)) {
        g_bdsASStatSkip++;
        BDSASLog([NSString stringWithFormat:@"跳过小说翻页：不在小说页 [%@]", vcName ?: @"无窗口"]);
        if (completion) completion();
        return;
    }
    if (!isManualTest && BDSASIsNovelMenuOpenInView(content, content, 0)) {
        // #22 图5 修复：若停在书籍封面/简介页且顶底菜单栏正展开，先轻点正文安全中部收起菜单，0.5s 后自动左滑进第 1 页正文
        BOOL isCover = BDSASWalkFindText(content, content, ^BOOL(NSString *t, CGRect box) {
            CGSize s = content.bounds.size;
            return t.length <= 40 && CGRectGetMinY(box) >= s.height * 0.25 && CGRectGetMaxY(box) <= s.height * 0.85 &&
                   ([t hasPrefix:@"简介："] || [t hasPrefix:@"简介:"] || [t isEqualToString:@"正在阅读"] ||
                    [t isEqualToString:@"已完结"] || [t containsString:@"万人评分"]);
        }, NULL, 0);
        if (isCover) {
            CGSize s = content.bounds.size;
            CGPoint midPt = CGPointMake(s.width * (0.44 + (CGFloat)arc4random_uniform(120) / 1000.0),
                                        s.height * (0.36 + (CGFloat)arc4random_uniform(100) / 1000.0));
            UIView *midHit = [content hitTest:midPt withEvent:nil];
            if (midHit && midHit.window == content && ![midHit isKindOfClass:UIControl.class]) {
                UITouch *t = [UITouch new];
                BDSASSendTouch(t, midHit, midPt, 0, NSProcessInfo.processInfo.systemUptime, YES);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    BDSASSendTouch(t, midHit, midPt, 3, NSProcessInfo.processInfo.systemUptime, NO);
                });
                BDSASLog(@"小说封面页：收起菜单栏，准备左滑进正文");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    if (gen == g_bdsASGen && g_bdsASRunning && g_bdsASPhase == BDSASPhaseIdle) {
                        BDSASExecuteNovelPageTurn(YES, gen, completion);
                    } else if (completion) {
                        completion();
                    }
                });
                return;
            }
        }
        g_bdsASStatSkip++;
        BDSASLog(@"暂停小说翻页：阅读菜单栏展开中");
        if (completion) completion();
        return;
    }

    // 严格在正文安全带选 Y 锚点（0.16 ~ 0.66，彻底远离底部 0.80~1.00 广告栏）
    static const CGFloat yAnchors[] = { 0.18, 0.25, 0.32, 0.39, 0.46, 0.53, 0.60, 0.65 };
    CGSize scr = content.bounds.size;
    CGFloat safeYFrac = yAnchors[arc4random_uniform(8)] + ((CGFloat)arc4random_uniform(20) - 10.0) / 1000.0;
    safeYFrac = MIN(MAX(safeYFrac, 0.16), 0.66);

    // 路径 1：平滑拖拽阅读器 ScrollView（横向 BDReaderHorizontalScrollView 或 竖向 BDReaderVerticalCollectionView）
    if (readerScroll && readerScroll.window) {
        CGFloat pageW = readerScroll.bounds.size.width;
        CGFloat pageH = readerScroll.bounds.size.height;
        CGFloat curX = readerScroll.contentOffset.x;
        CGFloat curY = readerScroll.contentOffset.y;
        CGFloat minX = -readerScroll.adjustedContentInset.left;
        CGFloat maxX = MAX(minX, readerScroll.contentSize.width - pageW + readerScroll.adjustedContentInset.right);
        CGFloat minY = -readerScroll.adjustedContentInset.top;
        CGFloat maxY = MAX(minY, readerScroll.contentSize.height - pageH + readerScroll.adjustedContentInset.bottom);

        BOOL canMoveH = isHoriz && (maxX - curX >= 16.0);
        BOOL canMoveV = !isHoriz && (maxY - curY >= 16.0);
        if (canMoveH || canMoveV) {
            g_bdsASPhase = BDSASPhaseTurningPage;
            CGFloat targetX = canMoveH ? MIN(curX + (readerScroll.pagingEnabled ? pageW : pageW * 0.96), maxX) : curX;
            CGFloat targetY = canMoveV ? MIN(curY + (readerScroll.pagingEnabled ? pageH : pageH * 0.78), maxY) : curY;
            id<UIScrollViewDelegate> del = readerScroll.delegate;

            // 同步发一条完全落在正文安全带（Y=0.16..0.66）的拟人触控轨迹
            CGPoint tStart = canMoveH
                ? CGPointMake(scr.width * (0.83 + (CGFloat)arc4random_uniform(70) / 1000.0), scr.height * safeYFrac)
                : CGPointMake(scr.width * (0.44 + (CGFloat)arc4random_uniform(140) / 1000.0), scr.height * 0.64);
            CGPoint tEnd = canMoveH
                ? CGPointMake(scr.width * (0.16 + (CGFloat)arc4random_uniform(90) / 1000.0),
                              scr.height * MIN(MAX(safeYFrac + ((CGFloat)arc4random_uniform(40) - 20.0) / 1000.0, 0.16), 0.66))
                : CGPointMake(tStart.x + ((CGFloat)arc4random_uniform(20) - 10.0), scr.height * 0.22);

            UIView *hitView = [content hitTest:tStart withEvent:nil];
            BOOL allowTouch = (hitView && hitView.window == content && !BDSASViewIsNovelAdOrBar(hitView));
            UITouch *touch = allowTouch ? [UITouch new] : nil;

            if (touch) BDSASSendTouch(touch, hitView, tStart, 0, NSProcessInfo.processInfo.systemUptime, YES);
            if ([del respondsToSelector:@selector(scrollViewWillBeginDragging:)]) {
                @try { [del scrollViewWillBeginDragging:readerScroll]; } @catch (NSException *e) { (void)e; }
            }

            int steps = 14 + (int)arc4random_uniform(5);
            double totalSec = 0.22 + (double)arc4random_uniform(90) / 1000.0;
            for (int i = 1; i <= steps; i++) {
                double frac = (double)i / (double)steps;
                double ease = 1.0 - pow(1.0 - frac, 2.3);
                CGFloat ix = curX + (targetX - curX) * (CGFloat)ease;
                CGFloat iy = curY + (targetY - curY) * (CGFloat)ease;
                CGPoint tp = CGPointMake(tStart.x + (tEnd.x - tStart.x) * (CGFloat)ease,
                                         tStart.y + (tEnd.y - tStart.y) * (CGFloat)ease);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(totalSec * frac * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    if (gen != g_bdsASGen && !isManualTest) return;
                    if (!readerScroll.window) return;
                    [readerScroll setContentOffset:CGPointMake(ix, iy) animated:NO];
                    if ([del respondsToSelector:@selector(scrollViewDidScroll:)]) {
                        @try { [del scrollViewDidScroll:readerScroll]; } @catch (NSException *e) { (void)e; }
                    }
                    if (touch) BDSASSendTouch(touch, hitView, tp, 1, NSProcessInfo.processInfo.systemUptime, NO);
                });
            }

            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((totalSec + 0.025) * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if (touch) BDSASSendTouch(touch, hitView, tEnd, 3, NSProcessInfo.processInfo.systemUptime, NO);
                if (gen != g_bdsASGen && !isManualTest) {
                    if (g_bdsASPhase == BDSASPhaseTurningPage) g_bdsASPhase = BDSASPhaseIdle;
                    return;
                }
                if (readerScroll.window) {
                    CGPoint targetPt = CGPointMake(targetX, targetY);
                    if ([del respondsToSelector:@selector(scrollViewWillEndDragging:withVelocity:targetContentOffset:)]) {
                        @try {
                            CGPoint vel = canMoveH ? CGPointMake(1.4, 0) : CGPointMake(0, 1.4);
                            [del scrollViewWillEndDragging:readerScroll withVelocity:vel targetContentOffset:&targetPt];
                        } @catch (NSException *e) { (void)e; }
                    }
                    [readerScroll setContentOffset:targetPt animated:NO];
                    if ([del respondsToSelector:@selector(scrollViewDidEndDragging:willDecelerate:)]) {
                        @try { [del scrollViewDidEndDragging:readerScroll willDecelerate:YES]; } @catch (NSException *e) { (void)e; }
                    }
                    if ([del respondsToSelector:@selector(scrollViewWillBeginDecelerating:)]) {
                        @try { [del scrollViewWillBeginDecelerating:readerScroll]; } @catch (NSException *e) { (void)e; }
                    }
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)),
                                   dispatch_get_main_queue(), ^{
                        if (readerScroll.window && [del respondsToSelector:@selector(scrollViewDidEndDecelerating:)]) {
                            @try { [del scrollViewDidEndDecelerating:readerScroll]; } @catch (NSException *e) { (void)e; }
                        }
                        g_bdsASStatNovelPage++;
                        BDSASLog(isManualTest
                                 ? (canMoveH ? @"试翻页：小说横向翻页成功" : @"试翻页：小说竖向翻页成功")
                                 : (canMoveH ? @"小说翻页成功（横向）" : @"小说翻页成功（竖向）"));
                        g_bdsASPhase = BDSASPhaseIdle;
                        if (completion) completion();
                    });
                } else {
                    g_bdsASPhase = BDSASPhaseIdle;
                    if (completion) completion();
                }
            });
            return;
        }
    }

    // 路径 2：仿真/覆盖/PageVC 模式（先送正文区横向触控，再调阅读器原生翻下一页；绝不碰底部广告）
    g_bdsASPhase = BDSASPhaseTurningPage;
    CGPoint tStart = CGPointMake(scr.width * (0.84 + (CGFloat)arc4random_uniform(60) / 1000.0), scr.height * safeYFrac);
    CGPoint tEnd   = CGPointMake(scr.width * (0.18 + (CGFloat)arc4random_uniform(80) / 1000.0),
                                 scr.height * MIN(MAX(safeYFrac + ((CGFloat)arc4random_uniform(36) - 18.0) / 1000.0, 0.16), 0.66));
    UIView *hitView = [content hitTest:tStart withEvent:nil];
    BOOL safeHit = (hitView && hitView.window == content && !BDSASViewIsNovelAdOrBar(hitView) && ![hitView isKindOfClass:UIControl.class]);

    BOOL nativeOK = BDSASTryNovelNativeNextPage(content);
    if (nativeOK) {
        if (safeHit) {
            UITouch *touch = [UITouch new];
            BDSASSendTouch(touch, hitView, tStart, 0, NSProcessInfo.processInfo.systemUptime, YES);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                BDSASSendTouch(touch, hitView, tEnd, 3, NSProcessInfo.processInfo.systemUptime, NO);
            });
        }
        g_bdsASStatNovelPage++;
        BDSASLog(isManualTest ? @"试翻页：阅读器原生翻页成功" : @"小说翻页成功（原生翻页）");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (g_bdsASPhase == BDSASPhaseTurningPage) g_bdsASPhase = BDSASPhaseIdle;
            if (completion) completion();
        });
        return;
    }

    // 路径 3：纯安全区右侧单点翻页兜底（仅当命中普通阅读视图且非广告/控件时执行，坐标锁在右侧中部 X=0.84..0.90, Y=0.28..0.56）
    CGPoint tapPt = CGPointMake(scr.width * (0.84 + (CGFloat)arc4random_uniform(60) / 1000.0),
                                scr.height * (0.28 + (CGFloat)arc4random_uniform(280) / 1000.0));
    UIView *tapHit = [content hitTest:tapPt withEvent:nil];
    if (tapHit && tapHit.window == content && !BDSASViewIsNovelAdOrBar(tapHit) &&
        ![tapHit isKindOfClass:UIControl.class] && !BDSASHasExcludedWord(BDSASViewText(tapHit) ?: @"")) {
        UITouch *touch = [UITouch new];
        BDSASSendTouch(touch, tapHit, tapPt, 0, NSProcessInfo.processInfo.systemUptime, YES);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.045 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            BDSASSendTouch(touch, tapHit, tapPt, 3, NSProcessInfo.processInfo.systemUptime, NO);
            g_bdsASStatNovelPage++;
            BDSASLog(isManualTest ? @"试翻页：右侧安全区翻页" : @"小说翻页（右侧安全区）");
            if (g_bdsASPhase == BDSASPhaseTurningPage) g_bdsASPhase = BDSASPhaseIdle;
            if (completion) completion();
        });
        return;
    }

    g_bdsASStatSkip++;
    BDSASLog([NSString stringWithFormat:@"跳过小说翻页：未找到安全正文区 [%@]", vcName ?: @"未知"]);
    g_bdsASPhase = BDSASPhaseIdle;
    if (completion) completion();
}

// 规则 D：安全关闭小说充值 / 买断 / VIP / 章节末福利弹窗（绝不点充值/购买/开通/支付按钮）
static BOOL BDSASClassIsNovelPayPopup(NSString *name) {
    if (!name.length) return NO;
    static NSArray<NSString *> *popupTokens;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        popupTokens = @[@"BBANovelBuy", @"BBANovelMutiBuy", @"BBANovelCharge",
                        @"BBANovelRecharge", @"BBANovelReaderVipPanel", @"BBANovelPopupView",
                        @"BBANovelReaderOperatingVipView", @"BBANovelAdFreePopupView",
                        @"BBANovelReaderDialogView", @"BBANovelAlertView", @"BBANovelGeneralAlert",
                        @"BBANovelChapterEndWelfare", @"BBANovelNewChaptersCharge",
                        @"BBANovelIncentiveVideoViewDialog", @"BBANovelIncentiveVideoViewHalfPanel",
                        @"BBANovelFontVipFloatingView", @"BBANovelAudioServicePurchase"];
    });
    for (NSString *tok in popupTokens) {
        if ([name containsString:tok]) return YES;
    }
    return NO;
}

static BOOL BDSASIsSafeDismissWord(NSString *t) {
    if (!t.length || t.length > 12) return NO;
    if (BDSASHasExcludedWord(t)) return NO;
    static NSArray<NSString *> *words;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        words = @[@"×", @"✕", @"✖", @"x", @"X", @"关闭", @"取消", @"暂不开通",
                  @"暂不购买", @"暂不充值", @"以后再说", @"下次再说", @"残忍拒绝",
                  @"不了", @"放弃", @"先逛逛", @"知道了", @"继续免费看", @"跳过"];
    });
    for (NSString *w in words) {
        if ([t isEqualToString:w]) return YES;
    }
    return NO;
}

static void BDSASFindPayCloseInSubtree(UIView *v, UIWindow *w, CGRect popupBox, UIView **best, int *bestScore, int depth) {
    if (!v || !w || depth > 48 || v.hidden || v.alpha < 0.05) return;
    if (BDSASOnScreen(v, w)) {
        NSString *t = BDSASViewText(v) ?: @"";
        NSString *cn = NSStringFromClass(v.class);
        CGRect box = [v convertRect:v.bounds toView:w];
        // 严格避开底部广告区以外的高危付费按钮
        if (!BDSASHasExcludedWord(t)) {
            int score = 0;
            BOOL byWord = BDSASIsSafeDismissWord(t);
            BOOL byClass = ([cn localizedCaseInsensitiveContainsString:@"close"] ||
                            [cn localizedCaseInsensitiveContainsString:@"cancel"] ||
                            [cn localizedCaseInsensitiveContainsString:@"dismiss"]) &&
                           ![cn containsString:@"WebView"];
            BOOL byAcc = (v.accessibilityLabel.length > 0 &&
                          ([v.accessibilityLabel containsString:@"关闭"] ||
                           [v.accessibilityLabel containsString:@"取消"] ||
                           [v.accessibilityLabel localizedCaseInsensitiveContainsString:@"close"]));
            if (byWord && box.size.width <= 140 && box.size.height <= 64) {
                score = 100;
            } else if ((byClass || byAcc) && box.size.width >= 12 && box.size.width <= 84 &&
                       box.size.height >= 12 && box.size.height <= 84) {
                score = 90;
            } else if ([v isKindOfClass:UIButton.class] && t.length == 0 &&
                       box.size.width >= 14 && box.size.width <= 54 &&
                       box.size.height >= 14 && box.size.height <= 54) {
                // 弹窗右上角或卡片正下方常见无字圆 × 图标按钮
                BOOL nearTopRight = (CGRectGetMaxX(box) >= CGRectGetMaxX(popupBox) - 70 &&
                                     CGRectGetMinY(box) <= CGRectGetMinY(popupBox) + 80);
                BOOL nearBotCenter = (fabs(CGRectGetMidX(box) - CGRectGetMidX(popupBox)) <= 45 &&
                                      CGRectGetMaxY(box) >= CGRectGetMaxY(popupBox) - 70 &&
                                      CGRectGetMidY(box) < w.bounds.size.height * 0.88);
                if (nearTopRight || nearBotCenter) score = 70;
            }
            if (score > *bestScore) {
                *bestScore = score;
                *best = v;
            }
        }
    }
    for (UIView *sub in v.subviews) {
        BDSASFindPayCloseInSubtree(sub, w, popupBox, best, bestScore, depth + 1);
    }
}

static BOOL BDSASTryCloseNovelPayPopup(UIWindow *content, NSArray<UIViewController *> *vcs, BDSASScreenScan *scan, BOOL onNovel) {
    if (!content) return NO;

    // 1) 检查是否弹出了小说充值 / 买断 / VIP / 福利类控制器（复用单遍收集的 vcs）
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        NSString *cn = NSStringFromClass(vc.class);
        if (!BDSASClassIsNovelPayPopup(cn)) continue;
        UIWindow *host = vc.view.window ?: content;
        CGRect pBox = vc.isViewLoaded ? [vc.view convertRect:vc.view.bounds toView:host] : host.bounds;
        UIView *closeBtn = nil;
        int bestScore = 0;
        if (vc.isViewLoaded) {
            BDSASFindPayCloseInSubtree(vc.view, host, pBox, &closeBtn, &bestScore, 0);
        }
        if (closeBtn && BDSASSafeSingleTap(closeBtn, host)) {
            g_bdsASStatPopupPay++;
            BDSASLog([NSString stringWithFormat:@"关闭弹窗：充值/买断页点关闭 [%@]", cn]);
            return YES;
        }
        if (vc.presentingViewController && !vc.isBeingDismissed) {
            [vc dismissViewControllerAnimated:YES completion:nil];
            g_bdsASStatPopupPay++;
            BDSASLog([NSString stringWithFormat:@"关闭弹窗：收起充值/买断页 [%@]", cn]);
            return YES;
        }
        if (vc.navigationController && vc.navigationController.viewControllers.count > 1) {
            [vc.navigationController popViewControllerAnimated:YES];
            g_bdsASStatPopupPay++;
            BDSASLog([NSString stringWithFormat:@"关闭弹窗：退回充值/买断页 [%@]", cn]);
            return YES;
        }
    }

    // 2) 复用单遍扫描抓到的覆盖层弹窗（BBANovelChargeView / VipView / DialogView / AlertView）
    if (scan.novelPayOverlay && scan.novelPayOverlayWin) {
        UIView *popupView = scan.novelPayOverlay;
        UIWindow *w = scan.novelPayOverlayWin;
        CGRect pBox = [popupView convertRect:popupView.bounds toView:w];
        UIView *closeBtn = nil;
        int bestScore = 0;
        BDSASFindPayCloseInSubtree(popupView, w, pBox, &closeBtn, &bestScore, 0);
        if (closeBtn && BDSASSafeSingleTap(closeBtn, w)) {
            g_bdsASStatPopupPay++;
            BDSASLog([NSString stringWithFormat:@"关闭弹窗：关闭充值/买断浮层 [%@]", NSStringFromClass(popupView.class)]);
            return YES;
        }
        for (NSString *sn in @[@"dismiss", @"close", @"hide", @"closeAction", @"dismissView"]) {
            SEL s = NSSelectorFromString(sn);
            if ([popupView respondsToSelector:s]) {
                @try {
                    ((void (*)(id, SEL))objc_msgSend)(popupView, s);
                    g_bdsASStatPopupPay++;
                    BDSASLog([NSString stringWithFormat:@"关闭弹窗：原生收起浮层 [%@]", NSStringFromClass(popupView.class)]);
                    return YES;
                } @catch (NSException *e) { (void)e; }
            }
        }
    }

    // 3) 文案兜底（复用单遍扫描结果，仅在小说阅读页中处理，绝不碰底部 22% 广告条）
    if (!onNovel || !scan.novelPayLabel || !scan.novelPayLabelWin) return NO;
    UIView *payLabel = scan.novelPayLabel;
    UIWindow *w = scan.novelPayLabelWin;
    CGSize scr = w.bounds.size;
    UIView *card = payLabel.superview;
    for (int i = 0; i < 6 && card.superview && card.superview != w; i++) {
        CGRect cb = [card convertRect:card.bounds toView:w];
        if (cb.size.width >= scr.width * 0.65 && cb.size.height >= 160) break;
        card = card.superview;
    }
    if (!card) return NO;
    CGRect cBox = [card convertRect:card.bounds toView:w];
    UIView *closeBtn = nil;
    int bestScore = 0;
    BDSASFindPayCloseInSubtree(card, w, cBox, &closeBtn, &bestScore, 0);
    if (closeBtn && bestScore >= 70 && BDSASSafeSingleTap(closeBtn, w)) {
        g_bdsASStatPopupPay++;
        BDSASLog(@"关闭弹窗：关闭小说充值/买断提示");
        return YES;
    }
    return NO;
}

// 公共辅助：在白卡/红卡容器及其父级遮罩中精准定位右上角（或卡片下方）安全 × 图标，绝不点任何领取/赚钱按钮
static UIView *BDSASFindCardTopRightClose(UIView *container, UIWindow *host, BOOL allowBottomCenter) {
    if (!container || !host) return nil;
    UIView *searchRoot = (container.superview && container.superview != host) ? container.superview : container;
    CGRect cBox = [container convertRect:container.bounds toView:host];
    UIView *closeBtn = nil;
    int bestScore = 0;
    BDSASFindPayCloseInSubtree(searchRoot, host, cBox, &closeBtn, &bestScore, 0);
    if (closeBtn) return closeBtn;

    __block UIView *iconClose = nil;
    __block CGFloat bestDist = CGFLOAT_MAX;
    void (^__block scanIcons)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || depth > 10 || v.hidden || v.alpha < 0.05) return;
        if (v != container && v != searchRoot && BDSASOnScreen(v, host)) {
            NSString *t = BDSASViewText(v) ?: @"";
            if (!BDSASHasExcludedWord(t) && t.length <= 2) {
                CGRect b = [v convertRect:v.bounds toView:host];
                if (b.size.width >= 12 && b.size.width <= 72 &&
                    b.size.height >= 12 && b.size.height <= 72 &&
                    fabs(b.size.width - b.size.height) <= 16) {
                    BOOL topRight = (CGRectGetMidX(b) >= CGRectGetMaxX(cBox) - 62 &&
                                     CGRectGetMidX(b) <= CGRectGetMaxX(cBox) + 32 &&
                                     CGRectGetMidY(b) >= CGRectGetMinY(cBox) - 52 &&
                                     CGRectGetMidY(b) <= CGRectGetMinY(cBox) + 64);
                    BOOL botCenter = allowBottomCenter &&
                                     (fabs(CGRectGetMidX(b) - CGRectGetMidX(cBox)) <= 42 &&
                                      CGRectGetMinY(b) >= CGRectGetMaxY(cBox) - 12 &&
                                      CGRectGetMaxY(b) <= CGRectGetMaxY(cBox) + 86);
                    if (topRight || botCenter) {
                        CGFloat d = topRight
                            ? hypot(CGRectGetMidX(b) - CGRectGetMaxX(cBox), CGRectGetMidY(b) - CGRectGetMinY(cBox))
                            : fabs(CGRectGetMidX(b) - CGRectGetMidX(cBox));
                        if (d < bestDist) { bestDist = d; iconClose = v; }
                    }
                }
            }
        }
        for (UIView *sub in v.subviews) scanIcons(sub, depth + 1);
    };
    scanIcons(searchRoot, 0);
    return iconClose;
}

static UIView *BDSASResolveCardContainerFromLabel(UIView *labelView, UIWindow *host) {
    if (!labelView || !host) return nil;
    CGSize scr = host.bounds.size;
    UIView *card = labelView.superview;
    UIView *best = nil;
    for (int i = 0; i < 8 && card && card != host; i++) {
        CGRect cb = [card convertRect:card.bounds toView:host];
        BOOL cardSized = cb.size.width >= scr.width * 0.56 && cb.size.width <= scr.width * 0.94 &&
                         cb.size.height >= 150 && cb.size.height <= scr.height * 0.82;
        if (cardSized) { best = card; break; }
        if (!card.superview || card.superview == host) break;
        card = card.superview;
    }
    return best ?: labelView.superview;
}

static BOOL BDSASFireTapGesturesOnView(UIView *start, UIWindow *host, int maxLevels);
static BOOL BDSASDirectTouch(UIView *view, CGPoint windowPoint);
static UIControl *BDSASSmallControlFromView(UIView *view, UIWindow *host, CGFloat maxW, CGFloat maxH);

// 只认标题正好是 title、而且本身不超过 160×80 的按钮。不上溯到整页那么大的控件。
static UIControl *BDSASSmallTitledControl(UIWindow *host, NSString *title, BOOL topRight) {
    if (!host || !title.length) return nil;
    CGSize scr = host.bounds.size;
    __block UIControl *found = nil;
    void (^__block walk)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || found || depth > 24 || v.hidden || v.alpha < 0.05) return;
        NSString *text = BDSASViewText(v);
        if ([text isEqualToString:title]) {
            CGRect box = [v convertRect:v.bounds toView:host];
            BOOL place = topRight
                ? (CGRectGetMidX(box) >= scr.width * 0.60 && CGRectGetMidY(box) <= scr.height * 0.22)
                : (CGRectGetMinY(box) >= scr.height * 0.25 && CGRectGetMaxY(box) <= scr.height * 0.85);
            if (place) {
                UIControl *ctrl = [v isKindOfClass:UIControl.class] ? (UIControl *)v : nil;
                if (!ctrl) {
                    for (UIView *parent = v.superview; parent && parent != host; parent = parent.superview) {
                        CGRect pb = [parent convertRect:parent.bounds toView:host];
                        if (pb.size.width > 160.0 || pb.size.height > 80.0) break;
                        if ([parent isKindOfClass:UIControl.class]) { ctrl = (UIControl *)parent; break; }
                    }
                }
                if (ctrl.enabled && ctrl.bounds.size.width <= 160.0 && ctrl.bounds.size.height <= 80.0 && ctrl.bounds.size.width >= 16.0) {
                    found = ctrl;
                    return;
                }
            }
        }
        for (UIView *sub in v.subviews) walk(sub, depth + 1);
    };
    walk(host, 0);
    return found;
}

static BOOL BDSASFireSmallTitledControl(UIWindow *host, NSString *title, BOOL topRight, NSString **detail) {
    UIControl *ctrl = BDSASSmallTitledControl(host, title, topRight);
    if (!ctrl) return NO;
    if (ctrl.enabled && ctrl.allTargets.count > 0) {
        [ctrl sendActionsForControlEvents:UIControlEventTouchUpInside];
        if (detail) *detail = [NSString stringWithFormat:@"%@ %.0fx%.0f", NSStringFromClass(ctrl.class), ctrl.bounds.size.width, ctrl.bounds.size.height];
        return YES;
    }
    if (BDSASFireTapGesturesOnView(ctrl, host, 1)) {
        if (detail) *detail = [NSString stringWithFormat:@"手势 %@ %.0fx%.0f", NSStringFromClass(ctrl.class), ctrl.bounds.size.width, ctrl.bounds.size.height];
        return YES;
    }
    return NO;
}

// 通知框只调「不允许」自己的处理，再收起。不点「允许」。
static BOOL BDSASInvokeNotifyDeny(UIWindow *host) {
    if (!host.rootViewController) return NO;
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    BDSASCollectVisibleVCs(host.rootViewController, vcs, 0);
    for (UIViewController *vc in vcs) {
        if (![vc isKindOfClass:UIAlertController.class]) continue;
        UIAlertController *alert = (UIAlertController *)vc;
        NSString *blob = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
        if (![blob containsString:@"想发送通知"] && ![blob containsString:@"包含兴趣内容"]) continue;
        for (UIAlertAction *action in alert.actions) {
            if (![action.title isEqualToString:@"不允许"]) continue;
            id handler = nil;
            @try { handler = [action valueForKey:@"handler"]; } @catch (NSException *e) { (void)e; }
            if (!handler) {
                Ivar iv = class_getInstanceVariable([action class], "_handler");
                if (iv) handler = object_getIvar(action, iv);
            }
            if ([handler isKindOfClass:NSClassFromString(@"NSBlock")]) {
                @try { ((void (^)(UIAlertAction *))handler)(action); } @catch (NSException *e) { (void)e; }
            }
            [alert.presentingViewController dismissViewControllerAnimated:YES completion:nil];
            return YES;
        }
    }
    return NO;
}

// 12.17.16：只给「选择兴趣」的「跳过」用。触发按钮自己的事件，不发模拟触摸。
static BOOL BDSASDirectDismiss(UIView *target, UIWindow *host) {
    if (!target || !host || !BDSASOnScreen(target, host)) return NO;
    for (UIView *v = target; v && v != host; v = v.superview) {
        if (![v isKindOfClass:UIControl.class]) continue;
        UIControl *c = (UIControl *)v;
        if (c.enabled && c.allTargets.count > 0) {
            BDSASLog([NSString stringWithFormat:@"直接触发：%@", NSStringFromClass(c.class)]);
            [c sendActionsForControlEvents:UIControlEventTouchUpInside];
            return YES;
        }
    }
    BDSASLog([NSString stringWithFormat:@"直接触发失败：%@，上层 %@",
        NSStringFromClass(target.class), NSStringFromClass(target.superview.class)]);
    return NO;
}

// 规则 E1（#21 始页弹窗）：图1「选择兴趣」——绝不选任何兴趣，随机 1–3s 后只点右上角「跳过」
static BOOL BDSASTryCloseSplashInterestPage(BDSASScreenScan *scan, NSTimeInterval now) {
    if (!scan.hasInterestPage || !scan.interestSkipBtn || !scan.interestSkipWin) {
        g_bdsASSplashSkipDue = 0;
        g_bdsASSplashSkipNoted = NO;
        return NO;
    }
    if (g_bdsASSplashSkipDue <= 0) {
        double waitSec = BDSASRandDelay(1.0, 3.0);
        g_bdsASSplashSkipDue = now + waitSec;
        if (!g_bdsASSplashSkipNoted) {
            g_bdsASSplashSkipNoted = YES;
            BDSASLog([NSString stringWithFormat:@"始页弹窗：发现「选择兴趣」，%.1fs 后点右上角「跳过」", waitSec]);
        }
        return NO;
    }
    if (now < g_bdsASSplashSkipDue) return NO;
    NSString *how = nil;
    if (!BDSASFireSmallTitledControl(scan.interestSkipWin, @"跳过", YES, &how)) {
        BDSASLog(@"始页弹窗：没找到右上角「跳过」按钮");
        return NO;
    }
    g_bdsASStatPopupSign++;
    g_bdsASSplashSkipDue = 0;
    g_bdsASSplashSkipNoted = NO;
    BDSASLog([NSString stringWithFormat:@"始页弹窗：已点右上角「跳过」 %@", how ?: @""]);
    return YES;
}

static BOOL BDSASInvokeNoArg(id obj, NSArray<NSString *> *names, NSString **usedName) {
    if (!obj) return NO;
    for (NSString *name in names) {
        SEL sel = NSSelectorFromString(name);
        if (![obj respondsToSelector:sel]) continue;
        NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
        if (!sig || sig.numberOfArguments != 2) continue;
        @try {
            ((void (*)(id, SEL))objc_msgSend)(obj, sel);
            if (usedName) *usedName = name;
            return YES;
        } @catch (NSException *e) { (void)e; }
    }
    return NO;
}

static BOOL BDSASInvokeControlClose(UIControl *control, NSString **detail) {
    if (![control isKindOfClass:UIControl.class] || control.allTargets.count == 0) return NO;
    for (id target in control.allTargets.allObjects) {
        if (!target || target == (id)[NSNull null]) continue;
        NSArray<NSString *> *actions = [control actionsForTarget:target forControlEvent:UIControlEventTouchUpInside];
        for (NSString *name in actions) {
            SEL sel = NSSelectorFromString(name);
            if (![target respondsToSelector:sel]) continue;
            NSMethodSignature *sig = [target methodSignatureForSelector:sel];
            if (!sig) continue;
            @try {
                if (sig.numberOfArguments == 2) {
                    ((void (*)(id, SEL))objc_msgSend)(target, sel);
                } else if (sig.numberOfArguments >= 3) {
                    ((void (*)(id, SEL, id))objc_msgSend)(target, sel, control);
                } else {
                    continue;
                }
                if (detail) *detail = [NSString stringWithFormat:@"[%@ %@]", NSStringFromClass([target class]), name];
                return YES;
            } @catch (NSException *e) { (void)e; }
        }
    }
    return NO;
}

static BOOL BDSASFireTapGesture(UIGestureRecognizer *gr) {
    if (![gr isKindOfClass:UITapGestureRecognizer.class] || !gr.enabled) return NO;
    Ivar targetsIvar = class_getInstanceVariable([UIGestureRecognizer class], "_targets");
    if (!targetsIvar) return NO;
    id targets = object_getIvar(gr, targetsIvar);
    if (![targets isKindOfClass:NSArray.class]) return NO;
    BOOL fired = NO;
    for (id pair in (NSArray *)targets) {
        if (!pair) continue;
        Ivar targetIvar = class_getInstanceVariable(object_getClass(pair), "_target");
        Ivar actionIvar = class_getInstanceVariable(object_getClass(pair), "_action");
        if (!targetIvar || !actionIvar) continue;
        id target = object_getIvar(pair, targetIvar);
        SEL action = *(SEL *)((uint8_t *)(__bridge void *)pair + ivar_getOffset(actionIvar));
        if (!target || target == (id)[NSNull null] || !action || ![target respondsToSelector:action]) continue;
        NSMethodSignature *sig = [target methodSignatureForSelector:action];
        if (!sig) continue;
        @try {
            if (sig.numberOfArguments == 2) {
                ((void (*)(id, SEL))objc_msgSend)(target, action);
            } else if (sig.numberOfArguments >= 3) {
                ((void (*)(id, SEL, id))objc_msgSend)(target, action, gr);
            } else {
                continue;
            }
            fired = YES;
        } @catch (NSException *e) { (void)e; }
    }
    return fired;
}

static BOOL BDSASFireTapGesturesOnView(UIView *start, UIWindow *host, int maxLevels) {
    UIView *v = start;
    for (int level = 0; v && v != host && level < maxLevels; level++, v = v.superview) {
        CGRect b = [v convertRect:v.bounds toView:host];
        if (b.size.width > CGRectGetWidth(host.bounds) * 0.55) break;
        for (UIGestureRecognizer *gr in v.gestureRecognizers) {
            if (BDSASFireTapGesture(gr)) return YES;
        }
    }
    return NO;
}

static BOOL BDSASDirectTouch(UIView *view, CGPoint windowPoint) {
    if (!view || !view.window) return NO;
    UITouch *touch = [UITouch new];
    SEL setTs = NSSelectorFromString(@"setTimestamp:");
    SEL setPh = NSSelectorFromString(@"setPhase:");
    SEL setCnt = NSSelectorFromString(@"setTapCount:");
    SEL setWin = NSSelectorFromString(@"setWindow:");
    SEL setView = NSSelectorFromString(@"setView:");
    SEL setLoc = NSSelectorFromString(@"_setLocationInWindow:resetPrevious:");
    if (![touch respondsToSelector:setLoc]) return NO;
    UIEvent *ev = ((id (*)(id, SEL))objc_msgSend)(UIApplication.sharedApplication, NSSelectorFromString(@"_touchesEvent"));
    @try {
        ((void (*)(id, SEL, NSTimeInterval))objc_msgSend)(touch, setTs, NSProcessInfo.processInfo.systemUptime);
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(touch, setPh, 0);
        ((void (*)(id, SEL, NSUInteger))objc_msgSend)(touch, setCnt, 1);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setWin, view.window);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setView, view);
        NSMethodSignature *sig = [touch methodSignatureForSelector:setLoc];
        if (!sig) return NO;
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        [inv setSelector:setLoc];
        CGPoint p = windowPoint;
        [inv setArgument:&p atIndex:2];
        BOOL reset = YES;
        [inv setArgument:&reset atIndex:3];
        [inv invokeWithTarget:touch];
        NSSet *set = [NSSet setWithObject:touch];
        [view touchesBegan:set withEvent:ev];
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(touch, setPh, 3);
        reset = NO;
        [inv setArgument:&p atIndex:2];
        [inv setArgument:&reset atIndex:3];
        [inv invokeWithTarget:touch];
        [view touchesEnded:set withEvent:ev];
        return YES;
    } @catch (NSException *e) {
        (void)e;
        return NO;
    }
}

static UIControl *BDSASSmallControlFromView(UIView *view, UIWindow *host, CGFloat maxW, CGFloat maxH) {
    for (UIView *v = view; v && v != host; v = v.superview) {
        if (![v isKindOfClass:UIControl.class]) continue;
        CGRect b = [v convertRect:v.bounds toView:host];
        if (b.size.width <= maxW && b.size.height <= maxH) return (UIControl *)v;
    }
    return nil;
}

static UIControl *BDSASEarnCloseControl(UIView *card, UIWindow *host) {
    if (!card || !host) return nil;
    UIView *root = (card.superview && card.superview != host) ? card.superview : card;
    CGRect cBox = [card convertRect:card.bounds toView:host];
    __block UIControl *best = nil;
    __block CGFloat bestDist = CGFLOAT_MAX;
    void (^__block scan)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || depth > 14 || v.hidden || v.alpha < 0.05) return;
        if ([v isKindOfClass:UIControl.class]) {
            CGRect b = [v convertRect:v.bounds toView:host];
            BOOL topRight = b.size.width >= 16 && b.size.width <= 96 &&
                            b.size.height >= 16 && b.size.height <= 96 &&
                            CGRectGetMidX(b) >= CGRectGetMaxX(cBox) - 80 &&
                            CGRectGetMidX(b) <= CGRectGetMaxX(cBox) + 40 &&
                            CGRectGetMidY(b) >= CGRectGetMinY(cBox) - 40 &&
                            CGRectGetMidY(b) <= CGRectGetMinY(cBox) + 80;
            if (topRight) {
                CGFloat d = hypot(CGRectGetMidX(b) - CGRectGetMaxX(cBox), CGRectGetMidY(b) - CGRectGetMinY(cBox));
                if (d < bestDist) { bestDist = d; best = (UIControl *)v; }
            }
        }
        for (UIView *sub in v.subviews) scan(sub, depth + 1);
    };
    scan(root, 0);
    return best;
}

static UIView *BDSASFindNamedView(UIView *root, NSString *needle, int depth) {
    if (!root || !needle.length || depth > 28 || root.hidden || root.alpha < 0.05) return nil;
    if ([NSStringFromClass(root.class) containsString:needle]) return root;
    for (UIView *sub in root.subviews) {
        UIView *found = BDSASFindNamedView(sub, needle, depth + 1);
        if (found) return found;
    }
    return nil;
}

// 白卡右上角 72 点里的小视图。整张卡那么大的按钮不是 ×。
static UIView *BDSASEarnCornerPiece(UIView *card, UIWindow *host, CGRect cBox) {
    if (!card || !host) return nil;
    CGRect zone = CGRectMake(CGRectGetMaxX(cBox) - 72.0, CGRectGetMinY(cBox) - 12.0, 88.0, 88.0);
    __block UIControl *bestCtrl = nil;
    __block CGFloat bestCtrlArea = CGFLOAT_MAX;
    __block UIView *bestView = nil;
    __block CGFloat bestArea = CGFLOAT_MAX;
    void (^__block walk)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || depth > 16 || v.hidden || v.alpha < 0.05) return;
        if (v != card) {
            CGRect b = [v convertRect:v.bounds toView:host];
            BOOL inZone = CGRectIntersectsRect(b, zone);
            BOOL small = b.size.width >= 10.0 && b.size.width <= 88.0 &&
                         b.size.height >= 10.0 && b.size.height <= 88.0;
            if (inZone && small) {
                CGFloat area = b.size.width * b.size.height;
                if ([v isKindOfClass:UIControl.class] && area < bestCtrlArea) {
                    bestCtrlArea = area;
                    bestCtrl = (UIControl *)v;
                }
                if (area < bestArea) { bestArea = area; bestView = v; }
            }
        }
        for (UIView *sub in v.subviews) walk(sub, depth + 1);
    };
    walk(card, 0);
    if (card.superview && card.superview != host) walk(card.superview, 0);
    return bestCtrl ?: bestView;
}

// 12.17.21 诊断：× 是白卡里 20×20 的 UIButton，动作 closeControlClicked。
// 它离白卡顶上约 91 点，不在右上角 72 点里。整张卡的动作是 bgControlClicked，不能点。
static UIControl *BDSASControlWithTouchAction(UIView *root, NSString *actionName, CGFloat maxSide) {
    if (!root || !actionName.length) return nil;
    __block UIControl *found = nil;
    void (^__block walk)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || found || depth > 16 || v.hidden || v.alpha < 0.05) return;
        if ([v isKindOfClass:UIControl.class]) {
            UIControl *c = (UIControl *)v;
            if (c.enabled && c.bounds.size.width <= maxSide && c.bounds.size.height <= maxSide) {
                for (id raw in c.allTargets) {
                    id target = (raw == (id)NSNull.null) ? nil : raw;
                    NSArray *actions = [c actionsForTarget:target forControlEvent:UIControlEventTouchUpInside];
                    if ([actions containsObject:actionName]) {
                        found = c;
                        return;
                    }
                }
            }
        }
        for (UIView *sub in v.subviews) walk(sub, depth + 1);
    };
    walk(root, 0);
    return found;
}

// 累计获得白卡：只点白卡自己的右上角 ×。整层弹窗的右上角是屏幕角，点那里关不掉。
static BOOL BDSASDismissEarnCard(UIView *label, UIWindow *host) {
    if (!host || !label) return NO;
    UIView *white = BDSASResolveCardContainerFromLabel(label, host);
    UIView *popup = BDSASFindNamedView(host, @"BDPGrowthSystemWelfarePackageWithdrawalView", 0);
    UIView *card = white ?: label.superview;
    if (popup) {
        CGRect p = [popup convertRect:popup.bounds toView:host];
        BOOL popupIsCard = p.size.width <= CGRectGetWidth(host.bounds) * 0.94
            && p.size.width >= CGRectGetWidth(host.bounds) * 0.50
            && p.size.height >= 140 && p.size.height <= CGRectGetHeight(host.bounds) * 0.82;
        if (popupIsCard) card = popup;
    }
    if (!card) return NO;
    UIControl *namedClose = BDSASControlWithTouchAction(card, @"closeControlClicked", 88);
    if (!namedClose && card.superview) namedClose = BDSASControlWithTouchAction(card.superview, @"closeControlClicked", 88);
    if (namedClose) {
        [namedClose sendActionsForControlEvents:UIControlEventTouchUpInside];
        CGRect nb = [namedClose convertRect:namedClose.bounds toView:host];
        BDSASLog([NSString stringWithFormat:@"累计获得：已点关闭按钮 %.0fx%.0f", nb.size.width, nb.size.height]);
        return YES;
    }
    CGRect cBox = [card convertRect:card.bounds toView:host];
    UIView *searchRoot = (card.superview && card.superview != host) ? card.superview : card;
    __block UIView *best = nil;
    __block CGFloat bestDist = CGFLOAT_MAX;
    void (^__block scan)(UIView *, int) = ^(UIView *v, int depth) {
        if (!v || depth > 16 || v.hidden || v.alpha < 0.05) return;
        if (v != card && v != searchRoot && BDSASOnScreen(v, host)) {
            CGRect b = [v convertRect:v.bounds toView:host];
            BOOL sizeOK = b.size.width >= 18 && b.size.width <= 76 &&
                          b.size.height >= 18 && b.size.height <= 76;
            BOOL topRight = CGRectGetMidX(b) >= CGRectGetMaxX(cBox) - 86 &&
                            CGRectGetMidX(b) <= CGRectGetMaxX(cBox) + 36 &&
                            CGRectGetMidY(b) >= CGRectGetMinY(cBox) - 36 &&
                            CGRectGetMidY(b) <= CGRectGetMinY(cBox) + 86;
            if (sizeOK && topRight) {
                NSString *t = BDSASViewText(v) ?: @"";
                NSString *cn = NSStringFromClass(v.class);
                BOOL closeName = [cn localizedCaseInsensitiveContainsString:@"close"] ||
                                 [cn localizedCaseInsensitiveContainsString:@"cancel"];
                if (t.length <= 2 || closeName || [v isKindOfClass:UIControl.class]) {
                    CGFloat d = hypot(CGRectGetMidX(b) - CGRectGetMaxX(cBox), CGRectGetMidY(b) - CGRectGetMinY(cBox));
                    if ([v isKindOfClass:UIControl.class] || closeName || BDSASIsSafeDismissWord(t)) d -= 40;
                    if (d < bestDist) { bestDist = d; best = v; }
                }
            }
        }
        for (UIView *sub in v.subviews) scan(sub, depth + 1);
    };
    scan(searchRoot, 0);
    UIControl *button = [best isKindOfClass:UIControl.class] ? (UIControl *)best : BDSASEarnCloseControl(card, host);
    BOOL smallButton = button && button.bounds.size.width <= 80 && button.bounds.size.height <= 80;
    NSString *used = nil;
    if (smallButton && BDSASInvokeControlClose(button, &used)) {
        BDSASLog([NSString stringWithFormat:@"累计获得：已点右上角 × [%@ %@]", NSStringFromClass(button.class), used ?: @""]);
        return YES;
    }
    UIView *tapTarget = best ?: (smallButton ? button : nil);
    if (tapTarget && BDSASSafeSingleTap(tapTarget, host)) {
        CGRect b = [tapTarget convertRect:tapTarget.bounds toView:host];
        BDSASLog([NSString stringWithFormat:@"累计获得：已点右上角 × [%@ %.0fx%.0f]",
                  NSStringFromClass(tapTarget.class), b.size.width, b.size.height]);
        return YES;
    }
    // 用白卡自己的点坐标。SE2 屏是 375×667 点。投屏截图的像素不算。
    // 右上角经常碰到整张白卡按钮。那张按钮一点就是别的动作，不能拿来当 ×。
    UIView *piece = BDSASEarnCornerPiece(card, host, cBox);
    UIControl *pieceCtrl = [piece isKindOfClass:UIControl.class] ? (UIControl *)piece : BDSASSmallControlFromView(piece, host, 88, 88);
    BOOL pieceSmall = pieceCtrl && pieceCtrl.bounds.size.width <= 88.0 && pieceCtrl.bounds.size.height <= 88.0;
    if (pieceSmall && pieceCtrl.enabled && pieceCtrl.allTargets.count > 0) {
        [pieceCtrl sendActionsForControlEvents:UIControlEventTouchUpInside];
        CGRect pb = [pieceCtrl convertRect:pieceCtrl.bounds toView:host];
        BDSASLog([NSString stringWithFormat:@"累计获得：已点右上角 ×，白卡 %.0fx%.0f，小按钮 %@ %.0fx%.0f",
                  cBox.size.width, cBox.size.height, NSStringFromClass(pieceCtrl.class), pb.size.width, pb.size.height]);
        return YES;
    }
    if (piece && BDSASFireTapGesturesOnView(piece, host, 2)) {
        CGRect pb = [piece convertRect:piece.bounds toView:host];
        BDSASLog([NSString stringWithFormat:@"累计获得：已点右上角 ×，白卡 %.0fx%.0f，小视图手势 %@ %.0fx%.0f",
                  cBox.size.width, cBox.size.height, NSStringFromClass(piece.class), pb.size.width, pb.size.height]);
        return YES;
    }
    CGPoint local = CGPointMake(CGRectGetMaxX(card.bounds) - 22.0, CGRectGetMinY(card.bounds) + 22.0);
    UIView *hit = [host hitTest:[card convertPoint:local toView:host] withEvent:nil];
    CGRect hBox = hit ? [hit convertRect:hit.bounds toView:host] : CGRectZero;
    NSString *pieceText = @"右上角没有小视图";
    if (piece) {
        CGRect pb = [piece convertRect:piece.bounds toView:host];
        pieceText = [NSString stringWithFormat:@"右上角 %@ %.0fx%.0f", NSStringFromClass(piece.class), pb.size.width, pb.size.height];
    }
    BDSASLog([NSString stringWithFormat:@"累计获得：没点整张按钮 %@ %.0fx%.0f，白卡 %.0fx%.0f，%@",
              hit ? NSStringFromClass(hit.class) : @"无", hBox.size.width, hBox.size.height,
              cBox.size.width, cBox.size.height, pieceText]);
    return NO;
}

// 规则 E2（#21 首页弹窗）：图2「累计获得」只点右上角 ×；图3「想发送通知」只点「不允许」
static BOOL BDSASTryCloseHomePopups(BDSASScreenScan *scan, NSTimeInterval now) {
    BOOL hasNotify = (scan.hasNotifyDialogTitle && scan.notifyDenyBtn && scan.notifyDenyWin);
    BOOL hasEarn   = (scan.homeEarnCardLabel != nil && scan.homeEarnCardWin != nil);
    if (!hasNotify && !hasEarn) {
        g_bdsASHomePopupDue = 0;
        g_bdsASHomePopupNoted = NO;
        return NO;
    }
    if (g_bdsASHomePopupDue <= 0) {
        double waitSec = BDSASRandDelay(1.0, 5.0);
        g_bdsASHomePopupDue = now + waitSec;
        if (!g_bdsASHomePopupNoted) {
            g_bdsASHomePopupNoted = YES;
            BDSASLog([NSString stringWithFormat:(hasNotify ? @"首页弹窗：发现通知弹框，%.1fs 后点「不允许」" : @"首页弹窗：发现累计获得白卡，%.1fs 后点右上角 ×"), waitSec]);
        }
        return NO;
    }
    if (now < g_bdsASHomePopupDue) return NO;

    if (hasNotify) {
        NSString *how = nil;
        BOOL denied = BDSASInvokeNotifyDeny(scan.notifyDenyWin);
        if (!denied) denied = BDSASFireSmallTitledControl(scan.notifyDenyWin, @"不允许", NO, &how);
        if (denied) {
            g_bdsASStatPopupSign++;
            g_bdsASHomePopupDue = 0;
            g_bdsASHomePopupNoted = NO;
            BDSASLog([NSString stringWithFormat:@"首页弹窗：已点「不允许」 %@", how ?: @"弹框自己的处理"]);
            return YES;
        }
        BDSASLog(@"首页弹窗：没点到「不允许」");
        return NO;
    }

    if (BDSASDismissEarnCard(scan.homeEarnCardLabel, scan.homeEarnCardWin)) {
        g_bdsASStatPopupSign++;
        g_bdsASHomePopupDue = 0;
        g_bdsASHomePopupNoted = NO;
        return YES;
    }
    return NO;
}

// 规则 E3（#21 首页 & 图4 视频页签到红卡）：只点右上角 ×，绝不点「领取今日奖励 / 立即签到」
static BOOL BDSASTryCloseSignPopup(BDSASScreenScan *scan, NSTimeInterval now, BOOL onVideo) {
    BOOL isVideoSign = (scan.videoSignLabel != nil && scan.videoSignWin != nil);
    BOOL isHomeSign  = (scan.signPopupView != nil || scan.signLabelView != nil);
    BOOL allowed = (isVideoSign && BDSASPopupVideoOn()) ||
                   (isHomeSign && (onVideo ? BDSASPopupVideoOn() : BDSASPopupHomeOn()));
    if (!allowed) {
        g_bdsASSignPopupDue = 0;
        g_bdsASSignPopupNoted = NO;
        return NO;
    }
    if (g_bdsASSignPopupDue <= 0) {
        // 视频页图4签到红卡 1–3s 随机；首页签到弹窗 1–5s 随机
        double waitSec = (isVideoSign || onVideo) ? BDSASRandDelay(1.0, 3.0) : BDSASRandDelay(1.0, 5.0);
        g_bdsASSignPopupDue = now + waitSec;
        if (!g_bdsASSignPopupNoted) {
            g_bdsASSignPopupNoted = YES;
            BDSASLog([NSString stringWithFormat:@"发现签到红卡，随机停 %.1fs 后只点右上角 ×", waitSec]);
        }
        return NO;
    }
    if (now < g_bdsASSignPopupDue) return NO;

    UIView *container = nil;
    UIWindow *host = nil;
    if (isVideoSign) {
        host = scan.videoSignWin;
        container = BDSASResolveCardContainerFromLabel(scan.videoSignLabel, host);
    } else if (scan.signPopupView && scan.signPopupWin) {
        host = scan.signPopupWin;
        container = scan.signPopupView;
    } else if (scan.signLabelView && scan.signLabelWin) {
        host = scan.signLabelWin;
        container = BDSASResolveCardContainerFromLabel(scan.signLabelView, host);
    }
    if (!container || !host) return NO;

    UIView *closeBtn = BDSASFindCardTopRightClose(container, host, !isVideoSign);
    if (closeBtn && BDSASSafeSingleTap(closeBtn, host)) {
        g_bdsASStatPopupSign++;
        g_bdsASSignPopupDue = 0;
        g_bdsASSignPopupNoted = NO;
        BDSASLog(isVideoSign ? @"视频页弹窗：已点右上角 × 关闭签到红卡" : @"首页弹窗：已点 × 关闭启动签到弹窗");
        return YES;
    }

    if (scan.signPopupView) {
        for (NSString *sn in @[@"dismiss", @"close", @"hide", @"closeAction", @"dismissView"]) {
            SEL s = NSSelectorFromString(sn);
            if ([scan.signPopupView respondsToSelector:s]) {
                @try {
                    ((void (*)(id, SEL))objc_msgSend)(scan.signPopupView, s);
                    g_bdsASStatPopupSign++;
                    g_bdsASSignPopupDue = 0;
                    g_bdsASSignPopupNoted = NO;
                    BDSASLog(@"关闭弹窗：已原生收起签到弹窗");
                    return YES;
                } @catch (NSException *e) { (void)e; }
            }
        }
    }
    return NO;
}

#pragma mark - 六、单线程互斥主调度循环（方案 A：2 秒单遍省电扫描，自动识别视频页 / 小说页）

static void BDSASScheduleTick(uint64_t gen);

static void BDSASTickOnce(uint64_t gen) {
    if (gen != g_bdsASGen || !g_bdsASRunning) return;

    // 正在执行滑动 / 翻页 / 返回 / 关弹窗时严格互斥，直接等下次巡检
    if (g_bdsASPhase != BDSASPhaseIdle) {
        BDSASScheduleTick(gen);
        return;
    }

    // ① 保护暂停（最高优先级）：后台 / 面板 / 键盘 / 无内容窗口
    UIWindow *content = BDSASContentWindow();
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        BDSASPanelOpen() || BDSASKeyboardVisible() || !content) {
        BDSASScheduleTick(gen);
        return;
    }

    // 单次收集可见控制器链，同时用于系统弹窗、敏感页、小说页与充值页判断
    NSMutableArray<UIViewController *> *vcs = [NSMutableArray array];
    if (content.rootViewController) BDSASCollectVisibleVCs(content.rootViewController, vcs, 0);
    NSString *sensReason = nil;
    BOOL matchedNovelVC = NO;
    BOOL matchedVideoVC = NO;
    for (UIViewController *vc in [vcs reverseObjectEnumerator]) {
        if ([vc isKindOfClass:UIAlertController.class]) {
            UIAlertController *alert = (UIAlertController *)vc;
            NSString *blob = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
            BOOL notifyAsk = [blob containsString:@"想发送通知"] || [blob containsString:@"包含兴趣内容"];
            // 12.16.01：通知询问要留下来点「不允许」。别的警告框仍整轮退出。
            if (!notifyAsk) {
                BDSASScheduleTick(gen);
                return;
            }
        }
        NSString *cn = NSStringFromClass(vc.class);
        if (!sensReason && BDSASClassIsSensitivePage(cn)) sensReason = cn;
        if (!matchedNovelVC && BDSASClassIsNovelReaderPage(cn)) matchedNovelVC = YES;
        if (!matchedVideoVC && BDSASClassIsVideoPage(cn)) matchedVideoVC = YES;
    }

    // 每轮只遍历 1 遍屏幕控件树，一次取齐所有状态（较此前每 1 秒扫 6 遍降耗 >90%）
    BDSASScreenScan *scan = BDSASRunSinglePassScan();
    if (!scan.unlockedTitleView) g_bdsASUnlockCloseTries = 0;
    if (!sensReason && scan.sensitiveWord.length) sensReason = scan.sensitiveWord;
    if (!sensReason && !matchedVideoVC && scan.hasWithdrawWord) sensReason = @"立即提现";
    if (!sensReason && !matchedVideoVC && BDSASHasWithdrawWebView(content, content, 0)) sensReason = @"提现网页";
    if (sensReason) {
        // 在登录/验证码/提现等敏感页静默暂停；不永久锁死后续回到百度首页时自动进「视频」
        g_bdsASStartupEnteredVideo = NO;
        g_bdsASStartupVideoTries = 0;
        g_bdsASAutoEnterVideoDue = 0;
        if (!g_bdsASSensitiveNoted) {
            g_bdsASSensitiveNoted = YES;
            BDSASLog([NSString stringWithFormat:@"保护暂停：敏感页 [%@]", sensReason]);
        }
        BDSASScheduleTick(gen);
        return;
    }
    g_bdsASSensitiveNoted = NO;

    NSTimeInterval now = NSDate.date.timeIntervalSince1970;

    // 提前判定当前页面角色（用于防止首页新闻信息流广告卡误触发视频广告停留并卡死启动进视频）
    BOOL onNovel = matchedNovelVC || scan.hasReaderView;
    UIScrollView *chkFeed = nil;
    NSString *chkVC = nil;
    BOOL onVideo = !onNovel && BDSASIsOnVideoPage(content, &chkFeed, &chkVC);
    BOOL hasSecondary = (BDSASActiveSecondaryNav(content) != nil);
    BOOL onOtherTab = !onNovel && !onVideo && BDSASIsUserOnOtherTab(vcs);
    BOOL onHomeRoot = !onNovel && !onVideo && !hasSecondary && !onOtherTab;
    if (onVideo || onOtherTab || hasSecondary) {
        // 已在视频页或「我的/任务/二级页」时停止当前倒计时；之后若切回「百度」首页仍允许自动进「视频」
        if (g_bdsASStartupVideoTries > 0 && onVideo) {
            BDSASLog(@"启动完成：已复查确认进入「视频」页");
        }
        g_bdsASStartupEnteredVideo = NO;
        g_bdsASStartupVideoTries = 0;
        g_bdsASAutoEnterVideoDue = 0;
    }

    // 广告倒计时播放中（含「秒后可翻页/解锁/继续阅读」提示）：全面暂停滑动、翻页、返回与关广告
    if (scan.hasAdCountdown && !scan.hasAdFinished) {
        g_bdsASAdCountdownSeen = YES;
        g_bdsASAdDwellUntil = 0;
        g_bdsASAdDwellNoted = NO;
        if (!g_bdsASAdCountdownNoted) {
            g_bdsASAdCountdownNoted = YES;
            BDSASLog(@"广告倒计时/等待翻页中，暂停操作");
        }
        BDSASScheduleTick(gen);
        return;
    }
    g_bdsASAdCountdownNoted = NO;

    // 广告页短暂停留后直接干掉（有 × 点 ×，无 × 直接滑走/翻走）：
    // - 首页根节点仅响应全屏/带关闭按钮的插屏/开屏广告，忽略首页新闻列表里的普通新闻广告卡；
    // - 视频页信息流原生广告（#19）受独立开关「跳过视频流广告」控制，默认停 8–15 秒后直接滑走！
    BOOL videoAdTrigger = (onVideo && BDSASAdSkipOn() && scan.hasVideoFeedAd);
    BOOL adVisible = onHomeRoot
        ? (scan.hasAdFinished || scan.adCloseBtn != nil)
        : (scan.hasAdPresent || scan.hasAdFinished || videoAdTrigger);
    // 12.16.01：选择兴趣、累计获得、想发送通知在屏上时，不进广告 8–15 秒停留。
    BOOL startupPopup = BDSASPopupOn() && (
        (BDSASPopupSplashOn() && scan.hasInterestPage && scan.interestSkipBtn != nil) ||
        (BDSASPopupHomeOn() && scan.homeEarnCardLabel != nil) ||
        (BDSASPopupHomeOn() && scan.hasNotifyDialogTitle && scan.notifyDenyBtn != nil) ||
        (BDSASPopupVideoOn() && scan.hasRewardTitle));
    if (startupPopup) {
        adVisible = NO;
        g_bdsASAdDwellUntil = 0;
        g_bdsASAdDwellNoted = NO;
    }
    if (!adVisible) {
        g_bdsASAdDwellUntil = 0;
        g_bdsASAdDwellNoted = NO;
        g_bdsASAdCountdownSeen = NO;
    } else {
        if (g_bdsASAdDwellUntil <= 0) {
            BOOL afterCountdown = (g_bdsASAdCountdownSeen || scan.hasAdFinished);
            double stay = afterCountdown
                ? BDSASRandDelay(1.5, 3.0)
                : BDSASRandDelay((double)BDSASAdStayMin(), (double)BDSASAdStayMax());
            g_bdsASAdDwellUntil = now + stay;
            if (!g_bdsASAdDwellNoted) {
                g_bdsASAdDwellNoted = YES;
                BDSASLog([NSString stringWithFormat:(afterCountdown ? @"广告播完，停 %.1fs 后跳过" : (videoAdTrigger ? @"发现视频流广告，停 %.1fs 后滑走" : @"发现广告，停 %.1fs 后干掉")), stay]);
            }
        }
        if (now < g_bdsASAdDwellUntil) {
            BDSASScheduleTick(gen);
            return;
        }
    }

    // ② 分页面安全弹窗关闭（始页 → 首页 → 视频页 → 广告 → 小说页，严格按独立开关执行）
    if (BDSASPopupOn() && now >= g_bdsASPopupCoolUntil) {
        BOOL closed = (BDSASPopupSplashOn() && BDSASTryCloseSplashInterestPage(scan, now)) ||
                      (BDSASPopupHomeOn()   && BDSASTryCloseHomePopups(scan, now)) ||
                      BDSASTryCloseSignPopup(scan, now, onVideo) ||
                      (BDSASPopupVideoOn()  && BDSASTryClaimContinuousVideoReward(scan)) ||
                      BDSASTryCloseFinishedAd(scan) ||
                      (BDSASPopupNovelOn()  && BDSASTryCloseUnlockedChapter(scan)) ||
                      (BDSASPopupNovelOn()  && BDSASTryCloseNovelPayPopup(content, vcs, scan, onNovel));
        if (closed) {
            g_bdsASPhase = BDSASPhaseClosingPopup;
            g_bdsASPopupCoolUntil = now + 2.5;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if (gen == g_bdsASGen) g_bdsASPhase = BDSASPhaseIdle;
            });
            BDSASScheduleTick(gen);
            return;
        }
    }

    // 若始页/首页/签到弹窗正处于随机等待关闭期，先停手等它关完再继续后续动作
    if ((BDSASPopupSplashOn() && g_bdsASSplashSkipDue > 0 && now < g_bdsASSplashSkipDue) ||
        (BDSASPopupHomeOn()   && g_bdsASHomePopupDue > 0  && now < g_bdsASHomePopupDue) ||
        (g_bdsASSignPopupDue > 0 && now < g_bdsASSignPopupDue)) {
        BDSASScheduleTick(gen);
        return;
    }

    // #22 运行模式二选一（不再自动混猜）：1 = 看小说模式，0 = 刷视频模式（默认）
    if (BDSASWorkMode() == 1) {
        g_bdsASStartupEnteredVideo = YES;
        if (onNovel) {
            if (adVisible && g_bdsASAdDwellUntil > 0 && now >= g_bdsASAdDwellUntil) {
                g_bdsASAdDwellUntil = 0;
                g_bdsASAdDwellNoted = NO;
                g_bdsASAdCountdownSeen = NO;
                g_bdsASNovelDue = now + BDSASRandDelay((double)BDSASNovelMin(), (double)BDSASNovelMax());
                BDSASExecuteNovelPageTurn(NO, gen, nil);
                BDSASScheduleTick(gen);
                return;
            }
            if (g_bdsASNovelDue <= 0) {
                g_bdsASNovelDue = now + BDSASRandDelay((double)BDSASNovelMin(), (double)BDSASNovelMax());
            }
            if (now >= g_bdsASNovelDue) {
                g_bdsASNovelDue = now + BDSASRandDelay((double)BDSASNovelMin(), (double)BDSASNovelMax());
                BDSASExecuteNovelPageTurn(NO, gen, nil);
            }
        }
        BDSASScheduleTick(gen);
        return;
    }

    // 刷视频模式下若用户手动点进小说页，静默等待，不误触发视频上滑与返回
    if (onNovel) {
        g_bdsASStartupEnteredVideo = NO;
        g_bdsASStartupVideoTries = 0;
        g_bdsASAutoEnterVideoDue = 0;
        BDSASScheduleTick(gen);
        return;
    }

    // ②B 智能冷启进「视频」（仅刷视频模式 + 已登录态；未登录新号上号绝不乱点底栏「视频」）
    if (BDSASStartupAutoVideoOn() && !g_bdsASStartupEnteredVideo && onHomeRoot && !adVisible && !scan.hasInterestPage) {
        if (!BDSASIsAccountLoggedIn()) {
            if (!g_bdsASStartupUnloggedNoted) {
                g_bdsASStartupUnloggedNoted = YES;
                BDSASLog(@"检测到未登录态，保持首页不自动进「视频」");
            }
        } else {
            if (g_bdsASAutoEnterVideoDue <= 0) {
                double enterDelay = BDSASRandDelay(2.0, 5.0);
                g_bdsASAutoEnterVideoDue = now + enterDelay;
                BDSASLog([NSString stringWithFormat:@"已登录就绪，%.1fs 后自动进「视频」", enterDelay]);
                BDSASScheduleTick(gen);
                return;
            }
            if (now >= g_bdsASAutoEnterVideoDue) {
                g_bdsASStartupVideoTries++;
                BOOL tapped = BDSASTapVideoTab(content);
                if (g_bdsASStartupVideoTries >= 3) {
                    g_bdsASStartupEnteredVideo = YES;
                    g_bdsASAutoEnterVideoDue = 0;
                    BDSASLog(tapped ? @"启动完成：已尝试点「视频」栏（第3次）" : @"未能找到底栏「视频」，结束本次自动进视频");
                } else {
                    // 2.2s 后下一轮自动复查 BDSASIsOnVideoPage，确认真的切过去再销账
                    g_bdsASAutoEnterVideoDue = now + 2.2;
                    BDSASLog([NSString stringWithFormat:(tapped ? @"已点底栏「视频」（第%d次），2秒后复查" : @"底栏「视频」暂未就绪（第%d次），稍后重试"), g_bdsASStartupVideoTries]);
                }
                BDSASScheduleTick(gen);
                return;
            } else {
                BDSASScheduleTick(gen);
                return;
            }
        }
    }

    // 信息流无 × 广告卡片（如图 1「点击重播」/ 图 2「上滑继续观看·立即打开」）停留满 1–5s 直接主动上滑跳过
    if (adVisible && g_bdsASAdDwellUntil > 0 && now >= g_bdsASAdDwellUntil && BDSASMoveOn()) {
        g_bdsASAdDwellUntil = 0;
        g_bdsASAdDwellNoted = NO;
        g_bdsASAdCountdownSeen = NO;
        g_bdsASSwipeDue = now + BDSASRandDelay((double)BDSASSwipeMin(), (double)BDSASSwipeMax());
        BDSASLog(@"信息流广告停留满，主动上滑跳过");
        BDSASExecuteSwipe(NO, NO, gen, nil);
        BDSASScheduleTick(gen);
        return;
    }

    // 计时自愈：防止外部操作或状态切换后计时器意外为 0
    if (BDSASMoveOn() && g_bdsASSwipeDue <= 0) {
        g_bdsASSwipeDue = now + BDSASRandDelay((double)BDSASSwipeMin(), (double)BDSASSwipeMax());
    }
    if (BDSASBackOn() && g_bdsASBackDue <= 0) {
        g_bdsASBackDue = now + BDSASRandDelay((double)BDSASBackMin(), (double)BDSASBackMax());
    }

    // ③ 定时返回（第三优先级：仅二级视频播放页，期间冻结滑动；绝不干扰「我的」/「提现」等非视频页）
    if (BDSASBackOn() && onVideo && hasSecondary && g_bdsASBackDue > 0 && now >= g_bdsASBackDue) {
        g_bdsASBackDue = now + BDSASRandDelay((double)BDSASBackMin(), (double)BDSASBackMax());
        BDSASExecuteTimedBack(NO, gen, nil);
        BDSASScheduleTick(gen);
        return;
    }

    // ④ 定时上下滑（第四优先级：仅视频播放页）
    if (BDSASMoveOn() && g_bdsASSwipeDue > 0 && now >= g_bdsASSwipeDue) {
        BOOL wantDown = BDSASDownOn() && !g_bdsASLastWasDown &&
                        ((NSInteger)arc4random_uniform(100) < BDSASDownPct());
        g_bdsASSwipeDue = now + BDSASRandDelay((double)BDSASSwipeMin(), (double)BDSASSwipeMax());
        BDSASExecuteSwipe(wantDown, NO, gen, nil);
        BDSASScheduleTick(gen);
        return;
    }

    BDSASScheduleTick(gen);
}

static void BDSASScheduleTick(uint64_t gen) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        BDSASTickOnce(gen);
    });
}

// 公共启停与参数刷新 API
static BOOL BDSAutoSwipeIsRunning(void) { return g_bdsASRunning; }

static void BDSAutoSwipeRescheduleTimers(void) {
    if (!g_bdsASRunning) return;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    g_bdsASSwipeDue = BDSASMoveOn()  ? (now + BDSASRandDelay((double)BDSASSwipeMin(), (double)BDSASSwipeMax())) : 0;
    g_bdsASBackDue  = BDSASBackOn()  ? (now + BDSASRandDelay((double)BDSASBackMin(),  (double)BDSASBackMax()))  : 0;
    g_bdsASNovelDue = BDSASNovelOn() ? (now + BDSASRandDelay((double)BDSASNovelMin(), (double)BDSASNovelMax())) : 0;
}

static void BDSAutoSwipeSetRunning(BOOL running) {
    g_bdsASRunning = running;
    g_bdsASGen++;
    g_bdsASPhase = BDSASPhaseIdle;
    g_bdsASAdCountdownNoted = NO;
    g_bdsASAdCountdownSeen = NO;
    g_bdsASAdDwellNoted = NO;
    g_bdsASAdDwellUntil = 0;
    g_bdsASSensitiveNoted = NO;
    g_bdsASConsecutiveSwipeFail = 0;
    g_bdsASUnlockCloseTries = 0;
    if (!running) {
        g_bdsASSwipeDue = 0;
        g_bdsASBackDue = 0;
        g_bdsASNovelDue = 0;
        BDSASLog(@"已停止自动上滑/翻页");
        BDSASNotifyChanged();
        return;
    }
    // 12.20.03：重开左球时若停在百度首页，重新允许自动进「视频」（已在我的/提现/二级页时下一拍自动跳过）
    g_bdsASStartupEnteredVideo = NO;
    g_bdsASStartupVideoTries = 0;
    g_bdsASAutoEnterVideoDue = 0;
    g_bdsASStartupUnloggedNoted = NO;
    BDSASLog([NSString stringWithFormat:@"已启动（滑:%@ %ld–%lds · 小说:%@ %ld–%lds · 退:%@ %ld–%lds）",
              BDSASMoveOn()  ? @"开" : @"关", (long)BDSASSwipeMin(), (long)BDSASSwipeMax(),
              BDSASNovelOn() ? @"开" : @"关", (long)BDSASNovelMin(), (long)BDSASNovelMax(),
              BDSASBackOn()  ? @"开" : @"关", (long)BDSASBackMin(),  (long)BDSASBackMax()]);
    BDSAutoSwipeRescheduleTimers();
    BDSASScheduleTick(g_bdsASGen);
    BDSASNotifyChanged();
}

static BOOL g_bdsASUserToggled = NO;

static void BDSAutoSwipeStartOnLaunch(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSInteger dayCount = BDSASContainerRunDayCount();
        NSInteger stopDay = BDSASStopAfterDay();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (!g_bdsASUserToggled && !g_bdsASRunning) {
                if (stopDay > 0 && dayCount >= stopDay) {
                    BDSASLog([NSString stringWithFormat:@"容器已运行第 %ld 天（第 %ld 天起启动停滑），保持绿球「停」",
                              (long)dayCount, (long)stopDay]);
                    BDSASNotifyChanged();
                } else {
                    BDSAutoSwipeSetRunning(YES);
                }
            }
        });
    });
}

static void BDSAutoSwipeTestSwipeOnce(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (g_bdsASPhase != BDSASPhaseIdle) return;
        BDSASExecuteSwipe(NO, YES, g_bdsASGen, nil);
    });
}

static void BDSAutoSwipeTestNovelPageOnce(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (g_bdsASPhase != BDSASPhaseIdle) return;
        BDSASExecuteNovelPageTurn(YES, g_bdsASGen, nil);
    });
}

static void BDSAutoSwipeTestBackOnce(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (g_bdsASPhase != BDSASPhaseIdle) return;
        BDSASExecuteTimedBack(YES, g_bdsASGen, nil);
    });
}

static NSString *BDSAutoSwipeStatusSummary(void) {
    UIWindow *content = BDSASContentWindow();
    UIScrollView *feed = nil;
    NSString *vcName = @"无页面";
    BOOL onVideo = content ? BDSASIsOnVideoPage(content, &feed, &vcName) : NO;
    UIScrollView *novelScroll = nil;
    BOOL novelHoriz = YES;
    NSString *novelVC = nil;
    BOOL onNovel = content ? BDSASIsOnNovelPage(content, &novelScroll, &novelHoriz, &novelVC) : NO;
    if (!feed && content && !onNovel) feed = BDSASFindVideoFeedAcrossWindows(content, NULL);
    BOOL hasSecondary = content && (BDSASActiveSecondaryNav(content) != nil);

    NSString *pageTag = onNovel ? @"小说页✓" : (onVideo ? @"视频页✓" : @"非视频/小说页");
    NSString *displayVC = onNovel ? (novelVC ?: vcName) : vcName;
    NSString *listInfo = nil;
    if (onNovel) {
        listInfo = novelScroll
            ? [NSString stringWithFormat:@"小说%@ %@ %.0f×%.0f",
               novelHoriz ? @"横向" : @"竖向",
               NSStringFromClass(novelScroll.class),
               novelScroll.bounds.size.width, novelScroll.bounds.size.height]
            : @"小说仿真/原生翻页模式";
    } else {
        listInfo = feed
            ? [NSString stringWithFormat:@"%@ %.0f×%.0f (H=%.0f, P=%d)",
               NSStringFromClass(feed.class), feed.bounds.size.width, feed.bounds.size.height,
               feed.contentSize.height, feed.pagingEnabled ? 1 : 0]
            : @"未找到竖向列表";
    }
    NSInteger runDay = BDSASContainerRunDayCount();
    NSInteger stopDay = BDSASStopAfterDay();
    NSString *dayNote = (stopDay > 0)
        ? [NSString stringWithFormat:@"第 %ld 天（首启 %@ · 第 %ld 天起停滑）",
           (long)runDay, g_bdsASContainerFirstDate ?: @"今天", (long)stopDay]
        : [NSString stringWithFormat:@"第 %ld 天（首启 %@ · 不限天数）",
           (long)runDay, g_bdsASContainerFirstDate ?: @"今天"];
    return [NSString stringWithFormat:
        @"模式：%@ · 状态：%@ · 账号：%@\n"
         "容器运行：%@\n"
         "当前页：%@（%@｜%@）\n"
         "容器：%@\n"
         "视频滑：%llu（兜底 %llu） · 回滑 %llu · 小说翻页 %llu · 返回 %llu\n"
         "关弹窗：广告 %llu / 领取 %llu / 解锁 %llu / 充值买断 %llu / 始首签到 %llu · 跳过 %llu",
        BDSASWorkMode() == 1 ? @"看小说" : @"刷视频",
        BDSASPhaseName(g_bdsASPhase),
        BDSASIsAccountLoggedIn() ? @"已登录" : @"未登录",
        dayNote,
        displayVC ?: @"未知",
        pageTag,
        hasSecondary ? @"二级页可退" : @"底栏根页",
        listInfo,
        (unsigned long long)g_bdsASStatUpGesture,
        (unsigned long long)g_bdsASStatUpFallback,
        (unsigned long long)g_bdsASStatDown,
        (unsigned long long)g_bdsASStatNovelPage,
        (unsigned long long)g_bdsASStatBack,
        (unsigned long long)g_bdsASStatPopupAd,
        (unsigned long long)g_bdsASStatPopupClaim,
        (unsigned long long)g_bdsASStatPopupUnlock,
        (unsigned long long)g_bdsASStatPopupPay,
        (unsigned long long)g_bdsASStatPopupSign,
        (unsigned long long)g_bdsASStatSkip];
}

static NSString *BDSAutoSwipeRecentLogsText(void) {
    if (!g_bdsASLogs.count) return @"暂无运行记录";
    NSUInteger start = g_bdsASLogs.count > 8 ? (g_bdsASLogs.count - 8) : 0;
    NSArray<NSString *> *tail = [g_bdsASLogs subarrayWithRange:NSMakeRange(start, g_bdsASLogs.count - start)];
    return [tail componentsJoinedByString:@"\n"];
}

#pragma mark - 七、左侧固定「开/停」悬浮球（1:1 对齐 XingLanSwipe：54pt、左5/中+68.5、红开执行/绿停暂停）

static const void *BDSASDockButtonKey = &BDSASDockButtonKey;
static const CGFloat kBDSASDockSize = 54.0;
static const CGFloat kBDSASDockLeading = 5.0;
static const CGFloat kBDSASDockCenterOffset = 68.5; // 1:1 对齐 XingLanSwipe 原版（SE2 安全区中线 +68.5pt = 61.8%，正对桌面第 5 行图标）

@interface BDSASDockController : NSObject
+ (instancetype)shared;
- (void)attachOrRefresh;
- (void)refreshAppearance;
@end

@implementation BDSASDockController

+ (instancetype)shared {
    static BDSASDockController *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [BDSASDockController new]; });
    return inst;
}

- (void)applyStyleToButton:(UIButton *)btn {
    if (!btn) return;
    BOOL running = BDSAutoSwipeIsRunning();
    // 严格对齐 XingLanSwipe：红色「开」= 正在执行指令；绿色「停」= 已暂停/未运行
    btn.backgroundColor = running
        ? [UIColor colorWithRed:0.90 green:0.12 blue:0.16 alpha:0.90]
        : [UIColor colorWithRed:0.20 green:0.84 blue:0.38 alpha:0.94];
    [btn setTitle:(running ? @"开" : @"停") forState:UIControlStateNormal];
    btn.hidden = !BDSASDockOn();
}

- (void)refreshAppearance {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *overlay = BDSFloatingOverlayWindow();
        if (!overlay) return;
        UIButton *btn = objc_getAssociatedObject(overlay, BDSASDockButtonKey);
        if (btn) [self applyStyleToButton:btn];
    });
}

- (void)attachOrRefresh {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *overlay = BDSFloatingOverlayWindow();
        if (!overlay) return;
        UIView *container = overlay.rootViewController.view;
        UIButton *btn = objc_getAssociatedObject(overlay, BDSASDockButtonKey);
        if (!btn) {
            // 1:1 对齐 XingLanSwipe 原版 AutoLayout 锁定（无拖拽手势，彻底防止误触乱跑）
            btn = [UIButton buttonWithType:UIButtonTypeCustom];
            btn.translatesAutoresizingMaskIntoConstraints = NO;
            btn.layer.cornerRadius = kBDSASDockSize / 2.0;
            btn.layer.borderWidth = 1.5;
            btn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.80].CGColor;
            btn.layer.shadowColor = UIColor.blackColor.CGColor;
            btn.layer.shadowOpacity = 0.35;
            btn.layer.shadowRadius = 4.0;
            btn.layer.shadowOffset = CGSizeZero;
            btn.accessibilityLabel = @"自动上滑开关";
            [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
            btn.titleLabel.font = [UIFont boldSystemFontOfSize:22.0];
            btn.titleLabel.adjustsFontSizeToFitWidth = YES;
            btn.titleLabel.minimumScaleFactor = 0.72;
            [btn addTarget:self action:@selector(dockTapped:) forControlEvents:UIControlEventTouchUpInside];

            UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dockLongPressed:)];
            lp.minimumPressDuration = 0.35;
            lp.cancelsTouchesInView = YES;
            [btn addGestureRecognizer:lp];

            [container addSubview:btn];
            UILayoutGuide *safeArea = container.safeAreaLayoutGuide;
            [NSLayoutConstraint activateConstraints:@[
                [btn.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:kBDSASDockLeading],
                [btn.centerYAnchor constraintEqualToAnchor:safeArea.centerYAnchor constant:kBDSASDockCenterOffset],
                [btn.widthAnchor constraintEqualToConstant:kBDSASDockSize],
                [btn.heightAnchor constraintEqualToConstant:kBDSASDockSize],
            ]];
            objc_setAssociatedObject(overlay, BDSASDockButtonKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [self applyStyleToButton:btn];
        [container bringSubviewToFront:btn];
    });
}

- (void)dockTapped:(UIButton *)btn {
    g_bdsASUserToggled = YES;
    BDSAutoSwipeSetRunning(!BDSAutoSwipeIsRunning());
    [self applyStyleToButton:btn];
    [UIView animateWithDuration:0.10 animations:^{
        btn.transform = CGAffineTransformMakeScale(0.92, 0.92);
    } completion:^(BOOL finished) {
        (void)finished;
        [UIView animateWithDuration:0.12 animations:^{
            btn.transform = CGAffineTransformIdentity;
        }];
    }];
}

- (void)dockLongPressed:(UILongPressGestureRecognizer *)lp {
    if (lp.state != UIGestureRecognizerStateBegan) return;
    UIImpactFeedbackGenerator *fb = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [fb impactOccurred];
    if (g_bdsASOnOpenParams) g_bdsASOnOpenParams();
}

@end

#endif
