#import <Foundation/Foundation.h>
#import <CoreMotion/CoreMotion.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import <time.h>

// ============================================================================
//  BDSMotionSpoof.h —— 传感器拟人微晃引擎（64 位连续参数空间，仅插件 M 编译）
//  --------------------------------------------------------------------------
//  目标：
//    1. 覆盖百度极速版 7.30.0 实际采集的 4 项 CoreMotion 传感器（加速度计、
//       陀螺仪、姿态/重力、磁力计），消除平放群控机的死直线指纹。
//    2. 每容器独立 64 位随机种子（sensorSeed），衍生 12 维连续浮点姿态/节律/
//       地磁/MEMS 出厂零偏参数，组合空间 > 10^15，数学上杜绝多容器撞号。
//    3. 严格物理自洽（|gravity| ≡ 1.000g，角速度与姿态导数对齐），同时把
//       userAcceleration 锁死在 ≤ 0.045g、角速度 ≤ 0.14 rad/s，看视频/小说
//       期间绝对不会误触发「摇一摇 / 扭一扭」广告跳转。
// ============================================================================

#if !BDS_MANAGER_BUILD

typedef struct {
    uint64_t seed;
    int styleIdx;         // 0..4 姿态人设标签（仅用于自检展示）
    double basePitch;     // 俯仰角 0.14..1.36 rad (8°..78°)
    double baseRoll;      // 左右偏角 -0.49..+0.49 rad (-28°..+28°)
    double baseYaw;       // 指南针朝向 -π..+π
    double breathFreq;    // 呼吸节律 0.18..0.32 Hz
    double breathAmpP;    // 呼吸俯仰微幅 0.006..0.024 rad
    double breathAmpR;    // 呼吸侧倾微幅 0.004..0.016 rad
    double shiftFreq;     // 慢换手周期 75..240s
    double shiftAmpP;     // 换手俯仰漂移 0.04..0.16 rad
    double shiftAmpR;     // 换手侧倾漂移 0.03..0.12 rad
    double tremorFreq1;   // 手部微颤主频 1.4..3.8 Hz
    double tremorFreq2;   // 手部微颤次频 2.1..5.3 Hz
    double tremorAmpA;    // 手部微加速 0.004..0.020 g
    double tremorAmpG;    // 手部微角速 0.006..0.045 rad/s
    double phase1, phase2, phase3, phase4;
    double magStrength;   // 区域地磁强度 38..54 uT
    double magDip;        // 地磁倾角 0.68..1.08 rad (39°..62°)
    double biasAx, biasAy, biasAz; // MEMS 独立零偏 [-0.010, +0.010] g
    double biasGx, biasGy, biasGz; // 陀螺仪独立零偏 [-0.007, +0.007] rad/s
    double biasMx, biasMy, biasMz; // 磁力计独立零偏 [-3.5, +3.5] uT
} BDSMotionProfile;

typedef struct {
    double roll, pitch, yaw;
    CMAcceleration gravity;
    CMAcceleration userAccel;
    CMAcceleration totalAccel;
    CMRotationRate gyro;
    CMMagneticField mag;
} BDSMotionSample;

static BDSDiagCounter g_diagMotionSensors = {0, 0, 0};
static BDSMotionProfile g_bdsMotionProfile;
static uint64_t g_bdsMotionCachedSeed = 0;
static BOOL g_bdsMotionHooksInstalled = NO;

// 纯被动 CoreMotion 探针计数（只统计百度实际调用，绝不主动启动传感器）
static volatile uint64_t g_bdsMotionStartTotal   = 0;
static volatile uint64_t g_bdsMotionStartAccel   = 0;
static volatile uint64_t g_bdsMotionStartGyro    = 0;
static volatile uint64_t g_bdsMotionStartDM      = 0;
static volatile uint64_t g_bdsMotionStartMag     = 0;
static volatile uint64_t g_bdsMotionHandlerFires = 0;
static volatile uint64_t g_bdsMotionPullReads    = 0;
static NSMutableSet<NSString *> *g_bdsMotionSeenClasses = nil;
static NSObject *g_bdsMotionProbeLock = nil;

static inline uint64_t bds_motionLoad64(volatile uint64_t *p) {
    return __atomic_load_n(p, __ATOMIC_RELAXED);
}
static inline void bds_motionInc64(volatile uint64_t *p) {
    __atomic_fetch_add(p, 1, __ATOMIC_RELAXED);
}

static uint64_t bds_splitmix64(uint64_t *state) {
    uint64_t z = (*state += 0x9E3779B97F4A7C15ULL);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return z ^ (z >> 31);
}

static double bds_rand01(uint64_t *state) {
    return (double)(bds_splitmix64(state) >> 11) * (1.0 / 9007199254740992.0);
}

static double bds_randRange(uint64_t *state, double lo, double hi) {
    return lo + (hi - lo) * bds_rand01(state);
}

static double bds_clampD(double v, double lo, double hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

static NSString *BDSGenerateSensorSeedHex(void) {
    uint64_t v = 0;
    arc4random_buf(&v, sizeof(v));
    if (v == 0) v = 0x5A3C9E1B2D4F8A61ULL;
    return [NSString stringWithFormat:@"%016llX", (unsigned long long)v];
}

static uint64_t bds_parseSeedHex(NSString *hex) {
    if (!hex.length) return 0;
    unsigned long long val = 0;
    NSScanner *sc = [NSScanner scannerWithString:hex];
    if ([sc scanHexLongLong:&val] && val != 0) return (uint64_t)val;
    return 0;
}

static NSString *BDSMotionCurrentSeedHex(void) {
    NSString *s = cfgStr(@"sensorSeed", @"");
    if (bds_parseSeedHex(s) != 0) return s;
    static NSString *sFallbackSeed = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sFallbackSeed = BDSGenerateSensorSeedHex();
        // 首次缺种子时自动落盘，保证本容器重启后传感器指纹保持稳定
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!bds_parseSeedHex(cfgStr(@"sensorSeed", @""))) {
                saveConfigValues(@{@"sensorSeed": sFallbackSeed});
            }
        });
    });
    return sFallbackSeed;
}

static void bds_motionEnsureProfile(void) {
    uint64_t seed = bds_parseSeedHex(BDSMotionCurrentSeedHex());
    if (seed == 0) seed = 0x5A3C9E1B2D4F8A61ULL;
    if (g_bdsMotionCachedSeed == seed) return;

    uint64_t st = seed;
    BDSMotionProfile p;
    memset(&p, 0, sizeof(p));
    p.seed = seed;
    double styleRoll = bds_rand01(&st);
    if (styleRoll < 0.32) {
        p.styleIdx = 0; // 坐姿正持
        p.basePitch = bds_randRange(&st, 0.66, 1.18);
        p.baseRoll  = bds_randRange(&st, -0.24, 0.24);
    } else if (styleRoll < 0.58) {
        p.styleIdx = 1; // 靠坐单手握
        p.basePitch = bds_randRange(&st, 0.34, 0.78);
        p.baseRoll  = bds_randRange(&st, -0.44, 0.44);
    } else if (styleRoll < 0.78) {
        p.styleIdx = 2; // 轻倚斜持
        p.basePitch = bds_randRange(&st, 0.52, 1.05);
        p.baseRoll  = bds_randRange(&st, -0.36, 0.36);
    } else if (styleRoll < 0.90) {
        p.styleIdx = 3; // 支架/桌面轻托
        p.basePitch = bds_randRange(&st, 0.80, 1.34);
        p.baseRoll  = bds_randRange(&st, -0.16, 0.16);
    } else {
        p.styleIdx = 4; // 俯看近水平
        p.basePitch = bds_randRange(&st, 0.16, 0.46);
        p.baseRoll  = bds_randRange(&st, -0.32, 0.32);
    }
    p.baseYaw     = bds_randRange(&st, -M_PI, M_PI);
    p.breathFreq  = bds_randRange(&st, 0.18, 0.32);
    p.breathAmpP  = bds_randRange(&st, 0.006, 0.022);
    p.breathAmpR  = bds_randRange(&st, 0.004, 0.015);
    p.shiftFreq   = bds_randRange(&st, 0.0042, 0.0135);
    p.shiftAmpP   = bds_randRange(&st, 0.04, 0.15);
    p.shiftAmpR   = bds_randRange(&st, 0.03, 0.11);
    p.tremorFreq1 = bds_randRange(&st, 1.4, 3.8);
    p.tremorFreq2 = bds_randRange(&st, 2.1, 5.2);
    p.tremorAmpA  = bds_randRange(&st, 0.004, 0.019);
    p.tremorAmpG  = bds_randRange(&st, 0.006, 0.042);
    p.phase1      = bds_randRange(&st, 0.0, 2.0 * M_PI);
    p.phase2      = bds_randRange(&st, 0.0, 2.0 * M_PI);
    p.phase3      = bds_randRange(&st, 0.0, 2.0 * M_PI);
    p.phase4      = bds_randRange(&st, 0.0, 2.0 * M_PI);
    p.magStrength = bds_randRange(&st, 38.0, 54.0);
    p.magDip      = bds_randRange(&st, 0.68, 1.08);
    p.biasAx      = bds_randRange(&st, -0.010, 0.010);
    p.biasAy      = bds_randRange(&st, -0.010, 0.010);
    p.biasAz      = bds_randRange(&st, -0.010, 0.010);
    p.biasGx      = bds_randRange(&st, -0.007, 0.007);
    p.biasGy      = bds_randRange(&st, -0.007, 0.007);
    p.biasGz      = bds_randRange(&st, -0.007, 0.007);
    p.biasMx      = bds_randRange(&st, -3.5, 3.5);
    p.biasMy      = bds_randRange(&st, -3.5, 3.5);
    p.biasMz      = bds_randRange(&st, -3.5, 3.5);

    g_bdsMotionProfile = p;
    g_bdsMotionCachedSeed = seed;
}

static BDSMotionSample bds_motionSampleNow(void) {
    bds_motionEnsureProfile();
    BDSMotionProfile p = g_bdsMotionProfile;
    double t = (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000000.0;

    double wB = 2.0 * M_PI * p.breathFreq;
    double wS = 2.0 * M_PI * p.shiftFreq;
    double wT1 = 2.0 * M_PI * p.tremorFreq1;
    double wT2 = 2.0 * M_PI * p.tremorFreq2;

    double pitch = bds_clampD(
        p.basePitch + p.breathAmpP * sin(wB * t + p.phase1) + p.shiftAmpP * sin(wS * t + p.phase2),
        0.08, 1.46);
    double roll = bds_clampD(
        p.baseRoll + p.breathAmpR * sin(wB * 0.87 * t + p.phase3) + p.shiftAmpR * cos(wS * 0.79 * t + p.phase4),
        -0.62, 0.62);
    double yaw = p.baseYaw + 0.08 * sin(wS * 0.63 * t + p.phase1);
    while (yaw > M_PI) yaw -= 2.0 * M_PI;
    while (yaw < -M_PI) yaw += 2.0 * M_PI;

    // 精确解析时间导数（保证陀螺仪与姿态角变化严格物理一致）
    double dPitch = p.breathAmpP * wB * cos(wB * t + p.phase1) + p.shiftAmpP * wS * cos(wS * t + p.phase2);
    double dRoll  = p.breathAmpR * wB * 0.87 * cos(wB * 0.87 * t + p.phase3) - p.shiftAmpR * wS * 0.79 * sin(wS * 0.79 * t + p.phase4);
    double dYaw   = 0.08 * wS * 0.63 * cos(wS * 0.63 * t + p.phase1);

    // 重力单位向量：gx^2 + gy^2 + gz^2 === 1.0000
    double sp = sin(pitch), cp = cos(pitch);
    double sr = sin(roll),  cr = cos(roll);
    CMAcceleration grav;
    grav.x = sr * cp;
    grav.y = -sp;
    grav.z = -cr * cp;

    // 柔和手部微加速（严格限幅 <= 0.035g/轴，绝不触发摇一摇广告）
    CMAcceleration ua;
    ua.x = bds_clampD(p.tremorAmpA * (0.62 * sin(wT1 * t + p.phase1) + 0.38 * cos(wT2 * t + p.phase2)), -0.035, 0.035);
    ua.y = bds_clampD(p.tremorAmpA * (0.58 * cos(wT1 * 1.13 * t + p.phase3) + 0.42 * sin(wT2 * 0.91 * t + p.phase4)), -0.035, 0.035);
    ua.z = bds_clampD(p.tremorAmpA * (0.55 * sin(wT1 * 0.83 * t + p.phase2) + 0.45 * cos(wT2 * 1.07 * t + p.phase1)), -0.035, 0.035);

    CMAcceleration tot;
    tot.x = grav.x + ua.x + p.biasAx;
    tot.y = grav.y + ua.y + p.biasAy;
    tot.z = grav.z + ua.z + p.biasAz;

    // 柔和陀螺仪角速度（严格限幅 <= 0.12 rad/s，绝不触发扭一扭广告）
    CMRotationRate gy;
    gy.x = bds_clampD(dPitch + p.tremorAmpG * sin(wT1 * 0.95 * t + p.phase2) + p.biasGx, -0.12, 0.12);
    gy.y = bds_clampD(dRoll  + p.tremorAmpG * cos(wT1 * 1.09 * t + p.phase4) + p.biasGy, -0.12, 0.12);
    gy.z = bds_clampD(dYaw   + p.tremorAmpG * 0.7 * sin(wT2 * 0.77 * t + p.phase3) + p.biasGz, -0.12, 0.12);

    // 区域地磁向量投影到手机当前姿态（含每容器独立零偏与微弱热噪声）
    double bh = p.magStrength * cos(p.magDip);
    double bv = -p.magStrength * sin(p.magDip);
    double sy = sin(yaw), cy = cos(yaw);
    double mxWorld = bh * sy;
    double myWorld = bh * cy;
    CMMagneticField mg;
    mg.x = (mxWorld * cr - bv * sr) + p.biasMx + 0.22 * sin(wT1 * 0.6 * t + p.phase1);
    mg.y = (myWorld * cp + bv * sp) + p.biasMy + 0.22 * cos(wT1 * 0.5 * t + p.phase3);
    mg.z = (bv * cp * cr - myWorld * sp) + p.biasMz + 0.22 * sin(wT2 * 0.4 * t + p.phase2);

    BDSMotionSample s;
    s.roll = roll; s.pitch = pitch; s.yaw = yaw;
    s.gravity = grav;
    s.userAccel = ua;
    s.totalAccel = tot;
    s.gyro = gy;
    s.mag = mg;
    return s;
}

// ---- CoreMotion 数据读取钩子（运行时受 spoofMotionSensors 开关控制）----
static IMP orig_cm_accel = NULL;
static CMAcceleration new_cm_accel(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_cm_accel) return ((CMAcceleration (*)(id, SEL))orig_cm_accel)(self, _cmd);
        CMAcceleration z = {0, 0, -1};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().totalAccel;
}

static IMP orig_cm_gyro = NULL;
static CMRotationRate new_cm_gyro(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_cm_gyro) return ((CMRotationRate (*)(id, SEL))orig_cm_gyro)(self, _cmd);
        CMRotationRate z = {0, 0, 0};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().gyro;
}

static IMP orig_dm_gravity = NULL;
static CMAcceleration new_dm_gravity(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_dm_gravity) return ((CMAcceleration (*)(id, SEL))orig_dm_gravity)(self, _cmd);
        CMAcceleration z = {0, 0, -1};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().gravity;
}

static IMP orig_dm_userAccel = NULL;
static CMAcceleration new_dm_userAccel(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_dm_userAccel) return ((CMAcceleration (*)(id, SEL))orig_dm_userAccel)(self, _cmd);
        CMAcceleration z = {0, 0, 0};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().userAccel;
}

static IMP orig_dm_rotRate = NULL;
static CMRotationRate new_dm_rotRate(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_dm_rotRate) return ((CMRotationRate (*)(id, SEL))orig_dm_rotRate)(self, _cmd);
        CMRotationRate z = {0, 0, 0};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().gyro;
}

static IMP orig_cm_mag = NULL;
static CMMagneticField new_cm_mag(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        if (orig_cm_mag) return ((CMMagneticField (*)(id, SEL))orig_cm_mag)(self, _cmd);
        CMMagneticField z = {0, 0, 0};
        return z;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().mag;
}

static IMP orig_att_roll = NULL;
static double new_att_roll(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        return orig_att_roll ? ((double (*)(id, SEL))orig_att_roll)(self, _cmd) : 0.0;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().roll;
}

static IMP orig_att_pitch = NULL;
static double new_att_pitch(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        return orig_att_pitch ? ((double (*)(id, SEL))orig_att_pitch)(self, _cmd) : 0.0;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().pitch;
}

static IMP orig_att_yaw = NULL;
static double new_att_yaw(id self, SEL _cmd) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStatePassed);
        return orig_att_yaw ? ((double (*)(id, SEL))orig_att_yaw)(self, _cmd) : 0.0;
    }
    BDS_DIAG_RECORD(g_diagMotionSensors, BDSDiagStateChanged);
    return bds_motionSampleNow().yaw;
}

// ---- 探针辅助：记录实测数据对象真实类名；若遇 iOS 私有子类覆盖方法则当场补钩 ----
static void bds_motionHookIfDistinct(Class cls, SEL sel, IMP newImp, IMP *origSlot) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP cur = method_getImplementation(m);
    if (!cur || cur == newImp) return;
    if (origSlot && !*origSlot) *origSlot = cur;
    method_setImplementation(m, newImp);
}

static void bds_motionInspectDataObject(id obj, int kind) {
    if (!obj) return;
    Class cls = object_getClass(obj);
    if (!cls) return;
    NSString *name = NSStringFromClass(cls);
    if (!name.length) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        g_bdsMotionProbeLock = [NSObject new];
        g_bdsMotionSeenClasses = [NSMutableSet set];
    });
    BOOL isNew = NO;
    @synchronized(g_bdsMotionProbeLock) {
        if (![g_bdsMotionSeenClasses containsObject:name]) {
            if (g_bdsMotionSeenClasses.count < 8) [g_bdsMotionSeenClasses addObject:name];
            isNew = YES;
        }
    }
    if (!isNew) return;
    if (kind == 1) {
        bds_motionHookIfDistinct(cls, @selector(acceleration), (IMP)new_cm_accel, &orig_cm_accel);
    } else if (kind == 2) {
        bds_motionHookIfDistinct(cls, @selector(rotationRate), (IMP)new_cm_gyro, &orig_cm_gyro);
    } else if (kind == 3) {
        bds_motionHookIfDistinct(cls, @selector(gravity), (IMP)new_dm_gravity, &orig_dm_gravity);
        bds_motionHookIfDistinct(cls, @selector(userAcceleration), (IMP)new_dm_userAccel, &orig_dm_userAccel);
        bds_motionHookIfDistinct(cls, @selector(rotationRate), (IMP)new_dm_rotRate, &orig_dm_rotRate);
        if ([obj respondsToSelector:@selector(attitude)]) {
            id att = ((id (*)(id, SEL))objc_msgSend)(obj, @selector(attitude));
            if (att) {
                Class aCls = object_getClass(att);
                bds_motionHookIfDistinct(aCls, @selector(roll),  (IMP)new_att_roll,  &orig_att_roll);
                bds_motionHookIfDistinct(aCls, @selector(pitch), (IMP)new_att_pitch, &orig_att_pitch);
                bds_motionHookIfDistinct(aCls, @selector(yaw),   (IMP)new_att_yaw,   &orig_att_yaw);
            }
        }
    } else if (kind == 4) {
        bds_motionHookIfDistinct(cls, @selector(magneticField), (IMP)new_cm_mag, &orig_cm_mag);
    }
}

// ---- CMMotionManager 纯被动启动监听 & 主动拉取探针 ----
static IMP orig_cmm_startAccel = NULL;
static void new_cmm_startAccel(id self, SEL _cmd) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartAccel);
    if (orig_cmm_startAccel) ((void (*)(id, SEL))orig_cmm_startAccel)(self, _cmd);
}

static IMP orig_cmm_startAccelHandler = NULL;
static void new_cmm_startAccelHandler(id self, SEL _cmd, NSOperationQueue *queue, CMAccelerometerHandler handler) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartAccel);
    CMAccelerometerHandler origH = [handler copy];
    CMAccelerometerHandler wrapped = origH ? ^(CMAccelerometerData *data, NSError *err) {
        if (data) {
            bds_motionInc64(&g_bdsMotionHandlerFires);
            bds_motionInspectDataObject(data, 1);
        }
        origH(data, err);
    } : nil;
    if (orig_cmm_startAccelHandler) {
        ((void (*)(id, SEL, NSOperationQueue *, CMAccelerometerHandler))orig_cmm_startAccelHandler)(self, _cmd, queue, wrapped);
    }
}

static IMP orig_cmm_startGyro = NULL;
static void new_cmm_startGyro(id self, SEL _cmd) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartGyro);
    if (orig_cmm_startGyro) ((void (*)(id, SEL))orig_cmm_startGyro)(self, _cmd);
}

static IMP orig_cmm_startGyroHandler = NULL;
static void new_cmm_startGyroHandler(id self, SEL _cmd, NSOperationQueue *queue, CMGyroHandler handler) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartGyro);
    CMGyroHandler origH = [handler copy];
    CMGyroHandler wrapped = origH ? ^(CMGyroData *data, NSError *err) {
        if (data) {
            bds_motionInc64(&g_bdsMotionHandlerFires);
            bds_motionInspectDataObject(data, 2);
        }
        origH(data, err);
    } : nil;
    if (orig_cmm_startGyroHandler) {
        ((void (*)(id, SEL, NSOperationQueue *, CMGyroHandler))orig_cmm_startGyroHandler)(self, _cmd, queue, wrapped);
    }
}

static IMP orig_cmm_startDM = NULL;
static void new_cmm_startDM(id self, SEL _cmd) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartDM);
    if (orig_cmm_startDM) ((void (*)(id, SEL))orig_cmm_startDM)(self, _cmd);
}

static IMP orig_cmm_startDMFrame = NULL;
static void new_cmm_startDMFrame(id self, SEL _cmd, CMAttitudeReferenceFrame frame) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartDM);
    if (orig_cmm_startDMFrame) {
        ((void (*)(id, SEL, CMAttitudeReferenceFrame))orig_cmm_startDMFrame)(self, _cmd, frame);
    }
}

static IMP orig_cmm_startDMHandler = NULL;
static void new_cmm_startDMHandler(id self, SEL _cmd, NSOperationQueue *queue, CMDeviceMotionHandler handler) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartDM);
    CMDeviceMotionHandler origH = [handler copy];
    CMDeviceMotionHandler wrapped = origH ? ^(CMDeviceMotion *data, NSError *err) {
        if (data) {
            bds_motionInc64(&g_bdsMotionHandlerFires);
            bds_motionInspectDataObject(data, 3);
        }
        origH(data, err);
    } : nil;
    if (orig_cmm_startDMHandler) {
        ((void (*)(id, SEL, NSOperationQueue *, CMDeviceMotionHandler))orig_cmm_startDMHandler)(self, _cmd, queue, wrapped);
    }
}

static IMP orig_cmm_startDMFrameHandler = NULL;
static void new_cmm_startDMFrameHandler(id self, SEL _cmd, CMAttitudeReferenceFrame frame, NSOperationQueue *queue, CMDeviceMotionHandler handler) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartDM);
    CMDeviceMotionHandler origH = [handler copy];
    CMDeviceMotionHandler wrapped = origH ? ^(CMDeviceMotion *data, NSError *err) {
        if (data) {
            bds_motionInc64(&g_bdsMotionHandlerFires);
            bds_motionInspectDataObject(data, 3);
        }
        origH(data, err);
    } : nil;
    if (orig_cmm_startDMFrameHandler) {
        ((void (*)(id, SEL, CMAttitudeReferenceFrame, NSOperationQueue *, CMDeviceMotionHandler))orig_cmm_startDMFrameHandler)(self, _cmd, frame, queue, wrapped);
    }
}

static IMP orig_cmm_startMag = NULL;
static void new_cmm_startMag(id self, SEL _cmd) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartMag);
    if (orig_cmm_startMag) ((void (*)(id, SEL))orig_cmm_startMag)(self, _cmd);
}

static IMP orig_cmm_startMagHandler = NULL;
static void new_cmm_startMagHandler(id self, SEL _cmd, NSOperationQueue *queue, CMMagnetometerHandler handler) {
    bds_motionInc64(&g_bdsMotionStartTotal);
    bds_motionInc64(&g_bdsMotionStartMag);
    CMMagnetometerHandler origH = [handler copy];
    CMMagnetometerHandler wrapped = origH ? ^(CMMagnetometerData *data, NSError *err) {
        if (data) {
            bds_motionInc64(&g_bdsMotionHandlerFires);
            bds_motionInspectDataObject(data, 4);
        }
        origH(data, err);
    } : nil;
    if (orig_cmm_startMagHandler) {
        ((void (*)(id, SEL, NSOperationQueue *, CMMagnetometerHandler))orig_cmm_startMagHandler)(self, _cmd, queue, wrapped);
    }
}

static IMP orig_cmm_getAccel = NULL;
static CMAccelerometerData *new_cmm_getAccel(id self, SEL _cmd) {
    CMAccelerometerData *ret = orig_cmm_getAccel ? ((CMAccelerometerData *(*)(id, SEL))orig_cmm_getAccel)(self, _cmd) : nil;
    bds_motionInc64(&g_bdsMotionPullReads);
    if (ret) bds_motionInspectDataObject(ret, 1);
    return ret;
}

static IMP orig_cmm_getGyro = NULL;
static CMGyroData *new_cmm_getGyro(id self, SEL _cmd) {
    CMGyroData *ret = orig_cmm_getGyro ? ((CMGyroData *(*)(id, SEL))orig_cmm_getGyro)(self, _cmd) : nil;
    bds_motionInc64(&g_bdsMotionPullReads);
    if (ret) bds_motionInspectDataObject(ret, 2);
    return ret;
}

static IMP orig_cmm_getDM = NULL;
static CMDeviceMotion *new_cmm_getDM(id self, SEL _cmd) {
    CMDeviceMotion *ret = orig_cmm_getDM ? ((CMDeviceMotion *(*)(id, SEL))orig_cmm_getDM)(self, _cmd) : nil;
    bds_motionInc64(&g_bdsMotionPullReads);
    if (ret) bds_motionInspectDataObject(ret, 3);
    return ret;
}

static IMP orig_cmm_getMag = NULL;
static CMMagnetometerData *new_cmm_getMag(id self, SEL _cmd) {
    CMMagnetometerData *ret = orig_cmm_getMag ? ((CMMagnetometerData *(*)(id, SEL))orig_cmm_getMag)(self, _cmd) : nil;
    bds_motionInc64(&g_bdsMotionPullReads);
    if (ret) bds_motionInspectDataObject(ret, 4);
    return ret;
}

static void BDSInstallMotionHooks(void) {
    if (g_bdsMotionHooksInstalled) return;
    g_bdsMotionHooksInstalled = YES;
    bds_motionEnsureProfile();
    Class cls = nil;
    if ((cls = objc_getClass("CMAccelerometerData"))) {
        hookInst(cls, @selector(acceleration), (IMP)new_cm_accel, &orig_cm_accel);
    }
    if ((cls = objc_getClass("CMGyroData"))) {
        hookInst(cls, @selector(rotationRate), (IMP)new_cm_gyro, &orig_cm_gyro);
    }
    if ((cls = objc_getClass("CMDeviceMotion"))) {
        hookInst(cls, @selector(gravity), (IMP)new_dm_gravity, &orig_dm_gravity);
        hookInst(cls, @selector(userAcceleration), (IMP)new_dm_userAccel, &orig_dm_userAccel);
        hookInst(cls, @selector(rotationRate), (IMP)new_dm_rotRate, &orig_dm_rotRate);
    }
    if ((cls = objc_getClass("CMMagnetometerData"))) {
        hookInst(cls, @selector(magneticField), (IMP)new_cm_mag, &orig_cm_mag);
    }
    if ((cls = objc_getClass("CMAttitude"))) {
        hookInst(cls, @selector(roll), (IMP)new_att_roll, &orig_att_roll);
        hookInst(cls, @selector(pitch), (IMP)new_att_pitch, &orig_att_pitch);
        hookInst(cls, @selector(yaw), (IMP)new_att_yaw, &orig_att_yaw);
    }
    if ((cls = objc_getClass("CMMotionManager"))) {
        hookInst(cls, @selector(startAccelerometerUpdates), (IMP)new_cmm_startAccel, &orig_cmm_startAccel);
        hookInst(cls, @selector(startAccelerometerUpdatesToQueue:withHandler:), (IMP)new_cmm_startAccelHandler, &orig_cmm_startAccelHandler);
        hookInst(cls, @selector(startGyroUpdates), (IMP)new_cmm_startGyro, &orig_cmm_startGyro);
        hookInst(cls, @selector(startGyroUpdatesToQueue:withHandler:), (IMP)new_cmm_startGyroHandler, &orig_cmm_startGyroHandler);
        hookInst(cls, @selector(startDeviceMotionUpdates), (IMP)new_cmm_startDM, &orig_cmm_startDM);
        hookInst(cls, @selector(startDeviceMotionUpdatesUsingReferenceFrame:), (IMP)new_cmm_startDMFrame, &orig_cmm_startDMFrame);
        hookInst(cls, @selector(startDeviceMotionUpdatesToQueue:withHandler:), (IMP)new_cmm_startDMHandler, &orig_cmm_startDMHandler);
        hookInst(cls, @selector(startDeviceMotionUpdatesUsingReferenceFrame:toQueue:withHandler:), (IMP)new_cmm_startDMFrameHandler, &orig_cmm_startDMFrameHandler);
        hookInst(cls, @selector(startMagnetometerUpdates), (IMP)new_cmm_startMag, &orig_cmm_startMag);
        hookInst(cls, @selector(startMagnetometerUpdatesToQueue:withHandler:), (IMP)new_cmm_startMagHandler, &orig_cmm_startMagHandler);
        hookInst(cls, @selector(accelerometerData), (IMP)new_cmm_getAccel, &orig_cmm_getAccel);
        hookInst(cls, @selector(gyroData), (IMP)new_cmm_getGyro, &orig_cmm_getGyro);
        hookInst(cls, @selector(deviceMotion), (IMP)new_cmm_getDM, &orig_cmm_getDM);
        hookInst(cls, @selector(magnetometerData), (IMP)new_cmm_getMag, &orig_cmm_getMag);
    }
}

static NSString *BDSMotionStyleName(int idx) {
    switch (idx) {
        case 0: return @"坐姿正持";
        case 1: return @"靠坐单手握";
        case 2: return @"轻倚斜持";
        case 3: return @"支架轻托";
        default: return @"俯看平持";
    }
}

static NSString *BDSMotionProbeLine(void) {
    uint64_t st = bds_motionLoad64(&g_bdsMotionStartTotal);
    uint64_t sa = bds_motionLoad64(&g_bdsMotionStartAccel);
    uint64_t sg = bds_motionLoad64(&g_bdsMotionStartGyro);
    uint64_t sd = bds_motionLoad64(&g_bdsMotionStartDM);
    uint64_t sm = bds_motionLoad64(&g_bdsMotionStartMag);
    uint64_t hf = bds_motionLoad64(&g_bdsMotionHandlerFires);
    uint64_t pr = bds_motionLoad64(&g_bdsMotionPullReads);
    NSString *clsInfo = @"";
    if (g_bdsMotionProbeLock) {
        NSArray<NSString *> *list = nil;
        @synchronized(g_bdsMotionProbeLock) {
            if (g_bdsMotionSeenClasses.count) {
                list = [g_bdsMotionSeenClasses.allObjects sortedArrayUsingSelector:@selector(compare:)];
            }
        }
        if (list.count) {
            clsInfo = [NSString stringWithFormat:@"\n实测数据类：%@", [list componentsJoinedByString:@", "]];
        }
    }
    return [NSString stringWithFormat:
        @"探针：百度启动监听 %llu 次（加%llu/陀%llu/姿%llu/磁%llu）· 回调%llu/拉取%llu%@",
        st, sa, sg, sd, sm, hf, pr, clsInfo];
}

static NSString *BDSMotionSelfTestDetail(void) {
    if (!cfgBool(@"spoofMotionSensors", NO)) {
        return [NSString stringWithFormat:@"已关闭（透传真机静止传感器）\n%@", BDSMotionProbeLine()];
    }
    BDSMotionSample s = bds_motionSampleNow();
    BDSMotionProfile p = g_bdsMotionProfile;
    NSString *seedHex = BDSMotionCurrentSeedHex();
    NSString *shortSeed = seedHex.length >= 6 ? [seedHex substringToIndex:6] : seedHex;
    double gNorm = sqrt(s.gravity.x * s.gravity.x + s.gravity.y * s.gravity.y + s.gravity.z * s.gravity.z);
    return [NSString stringWithFormat:
        @"种子 #%@（%@ · 64位连续空间防重复）\n"
         "实时姿态：俯仰 %.1f° · 侧倾 %.1f° · 重力 |g|=%.3f\n"
         "微晃限幅：加速 (%.3f,%.3f,%.3f)g · 陀螺 (%.3f,%.3f,%.3f)\n"
         "地磁：(%.1f,%.1f,%.1f)μT · 已防摇一摇误触\n%@",
        shortSeed, BDSMotionStyleName(p.styleIdx),
        s.pitch * 180.0 / M_PI, s.roll * 180.0 / M_PI, gNorm,
        s.userAccel.x, s.userAccel.y, s.userAccel.z,
        s.gyro.x, s.gyro.y, s.gyro.z,
        s.mag.x, s.mag.y, s.mag.z,
        BDSMotionProbeLine()];
}

#endif
