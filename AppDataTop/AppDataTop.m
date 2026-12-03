#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static IMP g_origSection;
static IMP g_origSystem;
static BOOL g_installed;

static NSString *AppDataTopType(id item) {
    if (![item respondsToSelector:@selector(type)]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(item, @selector(type));
}

static NSUInteger AppDataTopSection(id self, SEL _cmd) {
    if ([AppDataTopType(self) isEqualToString:@"com.fouadraheb.appdata"]) return 0;
    if (g_origSection) return ((NSUInteger (*)(id, SEL))g_origSection)(self, _cmd);
    return 0;
}

static BOOL AppDataTopIsSystem(id self, SEL _cmd) {
    if ([AppDataTopType(self) isEqualToString:@"com.fouadraheb.appdata"]) return NO;
    if (g_origSystem) return ((BOOL (*)(id, SEL))g_origSystem)(self, _cmd);
    return NO;
}

static void AppDataTopPreferMenu(void) {
    NSUserDefaults *mark = [[NSUserDefaults alloc] initWithSuiteName:@"com.bds.appdatatop"];
    if ([mark boolForKey:@"menuDefault"]) return;
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:@"com.fouadraheb.appdata"];
    [prefs setBool:YES forKey:@"ForceTouchMenuEnabled"];
    [prefs setBool:NO forKey:@"SwipeUpEnabled"];
    [prefs setBool:NO forKey:@"SwipeDownEnabled"];
    [prefs synchronize];
    [mark setBool:YES forKey:@"menuDefault"];
    [mark synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"com.fouadraheb.appdata.swipeup-preferences-changed" object:nil];
}

static void AppDataTopInstall(void) {
    if (g_installed) return;
    Class cls = objc_getClass("SBSApplicationShortcutItem");
    if (!cls) return;
    Method section = class_getInstanceMethod(cls, @selector(sbh_shortcutSection));
    Method system = class_getInstanceMethod(cls, @selector(sbh_isSystemShortcut));
    if (!section && !system) return;
    if (section) g_origSection = method_setImplementation(section, (IMP)AppDataTopSection);
    if (system) g_origSystem = method_setImplementation(system, (IMP)AppDataTopIsSystem);
    g_installed = YES;
}

__attribute__((constructor))
static void AppDataTopStart(void) {
    AppDataTopPreferMenu();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        AppDataTopInstall();
    });
}
