#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import <math.h>
#import <time.h>

// ============================================================================
//  BDSAudioBrightnessSpoof.h —— 音量与屏幕亮度只读伪装（仅插件 M 编译）
//  --------------------------------------------------------------------------
//  目标：
//    1. 仅拦截只读读取方法（-[AVAudioSession outputVolume] / -[UIScreen brightness]），
//       不改物理外放音量、不改物理屏幕背光——手机继续保持完全静音与最暗省电。
//    2. 基于容器专属 64 位种子（sensorSeed）衍生连续浮点基准值（音量 0.2600–0.7200、
//       亮度 0.3600–0.7800 + 昼夜自然平滑偏移 + 极微缓慢波动），彻底杜绝多容器抽重。
// ============================================================================

#if !BDS_MANAGER_BUILD

static BDSDiagCounter g_diagAudioBrightness = {0, 0, 0};
static BOOL g_bdsAudioBrightHooksInstalled = NO;
static uint64_t g_bdsABSeedCached = 0;
static double g_bdsABBaseVol = 0.44;
static double g_bdsABBaseBright = 0.56;
static double g_bdsABPhaseV = 0.0;
static double g_bdsABPhaseB = 0.0;

static void bds_abEnsureProfile(void) {
    uint64_t seed = bds_parseSeedHex(BDSMotionCurrentSeedHex());
    if (seed == 0) seed = 0x5A3C9E1B2D4F8A61ULL;
    if (g_bdsABSeedCached == seed) return;

    // 使用独立域盐与传感器参数解耦，保证音量/亮度各自独立连续分布
    uint64_t st = seed ^ 0xA55A3C7E91D2B40FULL;
    g_bdsABBaseVol    = bds_randRange(&st, 0.26, 0.72);
    g_bdsABBaseBright = bds_randRange(&st, 0.36, 0.78);
    g_bdsABPhaseV     = bds_randRange(&st, 0.0, 2.0 * M_PI);
    g_bdsABPhaseB     = bds_randRange(&st, 0.0, 2.0 * M_PI);
    g_bdsABSeedCached = seed;
}

static float bds_abCurrentVolume(void) {
    bds_abEnsureProfile();
    double t = (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000000.0;
    double v = g_bdsABBaseVol + 0.022 * sin(t / 920.0 + g_bdsABPhaseV);
    return (float)bds_clampD(v, 0.24, 0.78);
}

static CGFloat bds_abCurrentBrightness(NSString **periodOut) {
    bds_abEnsureProfile();
    double t = (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000000.0;
    // 取东八区本地小时做自然昼夜微调（不触发 NSTimeZone hook 计数）
    time_t nowSec = time(NULL);
    struct tm lt;
    memset(&lt, 0, sizeof(lt));
    localtime_r(&nowSec, &lt);
    int hr = lt.tm_hour;
    double shift = 0.0;
    NSString *tag = @"傍晚";
    if (hr >= 9 && hr < 18) {
        shift = 0.06;
        tag = @"白天";
    } else if (hr >= 23 || hr < 7) {
        shift = -0.10;
        tag = @"夜间";
    }
    if (periodOut) *periodOut = tag;
    double b = g_bdsABBaseBright + shift + 0.018 * sin(t / 1140.0 + g_bdsABPhaseB);
    return (CGFloat)bds_clampD(b, 0.24, 0.84);
}

static IMP orig_ab_outputVolume = NULL;
static float new_ab_outputVolume(id self, SEL _cmd) {
    if (!cfgBool(@"spoofAudioBrightness", NO)) {
        BDS_DIAG_RECORD(g_diagAudioBrightness, BDSDiagStatePassed);
        return orig_ab_outputVolume ? ((float (*)(id, SEL))orig_ab_outputVolume)(self, _cmd) : 0.0f;
    }
    BDS_DIAG_RECORD(g_diagAudioBrightness, BDSDiagStateChanged);
    return bds_abCurrentVolume();
}

static IMP orig_ab_brightness = NULL;
static CGFloat new_ab_brightness(id self, SEL _cmd) {
    if (!cfgBool(@"spoofAudioBrightness", NO)) {
        BDS_DIAG_RECORD(g_diagAudioBrightness, BDSDiagStatePassed);
        return orig_ab_brightness ? ((CGFloat (*)(id, SEL))orig_ab_brightness)(self, _cmd) : 0.5;
    }
    BDS_DIAG_RECORD(g_diagAudioBrightness, BDSDiagStateChanged);
    return bds_abCurrentBrightness(NULL);
}

static void BDSInstallAudioBrightnessHooks(void) {
    if (g_bdsAudioBrightHooksInstalled) return;
    g_bdsAudioBrightHooksInstalled = YES;
    bds_abEnsureProfile();
    Class cls = objc_getClass("AVAudioSession");
    if (cls) {
        hookInst(cls, @selector(outputVolume), (IMP)new_ab_outputVolume, &orig_ab_outputVolume);
    }
    cls = objc_getClass("UIScreen");
    if (cls) {
        hookInst(cls, @selector(brightness), (IMP)new_ab_brightness, &orig_ab_brightness);
    }
}

static NSString *BDSAudioBrightnessSelfTestDetail(void) {
    if (!cfgBool(@"spoofAudioBrightness", NO)) return @"已关闭（透传真机物理音量与亮度）";
    NSString *period = @"傍晚";
    float vol = bds_abCurrentVolume();
    CGFloat br = bds_abCurrentBrightness(&period);
    return [NSString stringWithFormat:
        @"上报音量：%.1f%%（0.26–0.72 连续空间防重复）\n"
         "上报亮度：%.1f%%（%@昼夜自适应）\n"
         "物理外放与背光不受影响（继续保持静音最暗）",
        vol * 100.0f, (double)br * 100.0, period];
}

#endif
