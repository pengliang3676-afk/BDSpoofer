#import <Foundation/Foundation.h>
#import <CoreMotion/CoreMotion.h>
#import <objc/runtime.h>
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

static NSString *BDSMotionSelfTestDetail(void) {
    if (!cfgBool(@"spoofMotionSensors", NO)) return @"已关闭（透传真机静止传感器）";
    BDSMotionSample s = bds_motionSampleNow();
    BDSMotionProfile p = g_bdsMotionProfile;
    NSString *seedHex = BDSMotionCurrentSeedHex();
    NSString *shortSeed = seedHex.length >= 6 ? [seedHex substringToIndex:6] : seedHex;
    double gNorm = sqrt(s.gravity.x * s.gravity.x + s.gravity.y * s.gravity.y + s.gravity.z * s.gravity.z);
    return [NSString stringWithFormat:
        @"种子 #%@（%@ · 64位连续空间防重复）\n"
         "实时姿态：俯仰 %.1f° · 侧倾 %.1f° · 重力 |g|=%.3f\n"
         "微晃限幅：加速 (%.3f,%.3f,%.3f)g · 陀螺 (%.3f,%.3f,%.3f)\n"
         "地磁：(%.1f,%.1f,%.1f)μT · 已防摇一摇误触",
        shortSeed, BDSMotionStyleName(p.styleIdx),
        s.pitch * 180.0 / M_PI, s.roll * 180.0 / M_PI, gNorm,
        s.userAccel.x, s.userAccel.y, s.userAccel.z,
        s.gyro.x, s.gyro.y, s.gyro.z,
        s.mag.x, s.mag.y, s.mag.z];
}

#endif
