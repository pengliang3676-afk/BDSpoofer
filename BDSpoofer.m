//
//  BDSpoofer.m
//  百度极速版设备信息虚拟化插件（注入插件 M）
//  注入方式：TrollFools（不依赖 Substrate/ElleKit，使用 ObjC runtime + fishhook）
//  --------------------------------------------------------------------------
//  文件目录（与六级 UI / 六级自检完全对齐）：
//    【零、基础框架】原子操作、配置读写与迁移、诊断计数、Hook 工具、fishhook、容器 UDID
//    【一、基础】    UIDevice / NSProcessInfo / NSLocale / NSTimeZone / 运营商 / UIScreen / 磁盘
//    【二、中级】    电池电量 / IOKit 电源 / Wi-Fi / 本地 IP / 代理隐藏 / 已装 App 名单
//    【三、高级】    sysctl / CPU / 硬件对齐 / statfs / dlopen / 剪贴板 / 定位 / iCloud / 隐私权限
//    【四、王级】    IDFA / 百度 SDK(IDFV) / 百度定向指纹(含灵动岛/UA/屏幕网址 ua·cua) / Passport 登录建档
//    【五、神级】    CUID 五件套容器隔离 / 拦截启动时间上报 / 阻止金额提现统计上报
//    【六、禁区】    越狱路径与绕过(C/dyld/ObjC/Bundle) / Keychain / App Group / Cookie / 自定义 UA
//    【七、辅助工具】悬浮球独立窗口 / 播放页自动上滑 / 机型池套用
//    【八、六级 UI】 插件主面板 / 六级开关详情 / 统一六级可视化自检 / 只读 CUID 明文探针
//    【九、入口构造】constructor 启动装配（只装已开启模块的钩子，禁区关闭零挂钩）
//  --------------------------------------------------------------------------
//
//  12.08.02：六级自检「王级」增加「屏幕网址 ua/cua」一行。打开自检就能看改写样例前后、
//    真机像素 / 抽中像素、外层钩子有没有挂上。不用再靠提现探针 txt 判断这项。
//  12.08.01：重构六级 UI（基础/中级/高级/王级/神级/禁区）、统一可视化六级自检、修复灵动岛 statusBar=54、整理全文件代码注释。
//    【后补并入】把 inapp-shot-112901 上已验证的「屏幕网址改写」并进本分支（当时版本号仍写 12.08.01）。
//    增加内容：
//      - 定向屏幕开着时，改写请求 URL 里 ua / cua 的「宽_高_iphone_」前两段为抽中机型 native 像素
//        （例如 14 Pro → 1179_2556）；App 版本尾巴不动；UIScreen 仍是真机。
//      - 挂钩 NSURLSession dataTaskWithRequest / dataTaskWithURL 与 WKWebView loadRequest。
//      - 启动约 0.5 秒后再套一层外层钩子，让提现探针记到的是改后像素，而不是真机 750_1334。
//    来源提交：inapp-shot-112901 的 c7254dc（首次改写）+ 770c2ae（探针外层）。
//    未改：六级 UI、总一键/CUID 约定、机型池、电量、管理器行为。
//  12.07.02：电量改成按天刷新。每天第一次打开在 40%~90% 抽一次，当天接着掉到 25%。
//    开着每掉 1% 用 10~20 分钟，关掉仍用 40~90 分钟。两档速度仍由总一键定。
//  12.07.01：版本号改成发布日期。功能和 12.5.94 一样。
//  12.5.94：首次重置时再清反馈钥匙串、App Group 推送键、组内文件和 Cookie。
//  12.5.93：首次重置时再清 MTJ 钥匙串、推送、baiduopenuid、vipPurchase_ 前缀。
//  12.5.92：首次重置时清掉 OpenUDID 剪贴板槽、上次登录和安全模块钥匙串。
//  12.5.91：已解锁付费章节且没有 X、关闭时，点右上角倒三角，没有再点左下角返回。
//  12.5.90：自检「公开 API 返回值」里写出蜂窝。原始是系统读到的，当前是交给极速的。
//  12.5.89：没登记上基站时，按抽中的机型补 4G 或 5G。已经连着的仍用真实的。
//  12.5.88：统一这一版。功能和 12.4.06 一样，所有手机都装这一对。
//  12.4.06：管理器只留 arm64。iOS 15 会去跑 arm64e，那一份改不成旧链接，打开就退。
//  12.4.05：管理器和插件按 iOS 15 能加载的旧链接方式重打，避免 15 上一打开就退。
//  12.4.04：管理器安装不再要求先有 Crane，方便卸掉 Crane 后仍能装上打开。
//  12.4.03：管理器先单独试加载 Crane。Crane 自己崩溃时停在画面上，不再跟着退出。
//  12.4.02：管理器不再编进滑屏参数页，避免一点开就退。
//  12.4.01：上滑不再看列表在不在最前面。画面盖住列表时，按手指拖动去翻。
//  12.3.39：上滑挪到高级功能右边。参数里上下滑、返回、点击各自开关，每次打开都是关。
//  12.3.38：设备名跟抽中的机型，Wi-Fi 名字和厂商成套，只在连着 Wi-Fi 时报名字，剩余空间不再刚好一半，运营商跟这张卡。
//  12.3.37：管理器总一键在打开极速之前写入参数，并打开设备标识五项。
//  12.3.36：内网地址先抽段，192.168 占一半，10 和 172 各占四分之一。
//  12.3.35：总一键从三段内网里抽一个地址，这个容器一直报这一个。没抽过仍返回空。
//  12.3.34：反关联只把启动时间和 CPU 默认打开，其余保持原来的默认开。
//  12.3.33：反关联手动关掉也会弹回开。重启后仍是开。
//  12.3.32：反关联注入后一直开。广告标识没点一键基础或总一键之前关着。
//  12.3.31：没点总一键时，广告标识关，启动时间和 CPU 开。
//  12.3.30：退回 12.3.28、12.3.29。已经开过的容器重置不了，只有新容器才换 CUID。
//  12.3.29：设备标识开关已经开着时，这次重开也更换一次。清锁后本进程不再把旧值写回去。
//  12.3.28：设备标识总开关或子开关手动打开，清掉旧锁，下次重开更换一次。
//  12.3.27：滑屏默认关，手动开。上滑 125–185 秒，返回 420–720 秒。
//  12.3.26：上滑和返回不看页面，到点就执行。
//  12.3.25：底栏是视频就上滑，广告页也上滑。底栏是百度的首页不滑。
//  12.3.24：没读到关注时也读右边这一列的类名。
//  12.3.23：不猜点赞按钮。认不到时写出关注下面的类名。
//  12.3.22：不看点赞数字。关注下面的点赞按钮算有点赞。
//  12.3.21：点赞没有「点赞」两个字时，认右边点赞下面的数字。
//  12.3.20：返回间隔改成 60–120 秒。列表不在最前面时，改成在屏幕上向上滑。
//  12.3.19：返回间隔先改成 20–30 秒，方便测试。
//  12.3.18：出现立即支付或剩余支付时间，按返回处理。
//  12.3.17：不管主页，右边有关注和点赞，或出现广告，到点就上滑。
//  12.3.16：连续看视频奖励单独记在第三部分，点「立即领取」。
//  12.3.15：广告词往下扫深一点，父视图透明也继续看子视图。看到就记一笔。
//  12.3.14：图层命中到 PreventCheatUserActionObserveView 就上滑，不只靠视图树。
//  12.3.13：右上角红包认 BBALiteGrowthSystemPreventCheatUserActionObserveView。
//  12.3.12：上滑间隔改成 10–20 秒，返回仍是 420–720 秒。
//  12.3.11：右上角红包那一块按图层命中读类名，BBAConsoleWindow 是主窗口。
//  12.3.10：没有根控制器的窗口也扫。认不到时把右上角重叠视图的类名写出来。
//  12.3.09：红包任务认 BDPTaskBuoyView 和 BDPTaskProgressView。ActivityTimer 页面上没有。
//  12.3.08：红包转圈只认 BDPFlowVideoActivityTimerView 这个类，不认数字，不认图。
//  12.3.07：右上角红圈下面那串数字也算转圈，认到才上滑。
//  12.3.06：当前是广告页就暂停上滑和返回，时间不重算。播完再点关闭。
//  12.3.05：播完的广告右上角 X 没字，认「广告」右边那个按钮。
//  12.3.04：右上角 BDPFlowVideoActivityTimerView 在才上滑和返回，没有就暂停。返回后是主页再点视频。
//  12.3.03：返回到点就退，不看是不是播放页。退成功后如果是主页，再点视频。
//  12.3.02：视频页底下还有百度/视频/游戏/我的，也要上滑。没有关注或整页视频才算主页。
//  12.3.01：上滑和返回改回测试版，只在播放页动整页列表。
//  12.2.17：先看见广告，再把随后出现的 X 或关闭记成关闭弹窗=广告关闭。
//  12.2.16：只有出现 X 或关闭才点弹窗。展示广告不动。
//  12.2.15：滑屏日志不再把全局数组地址传进函数。
//  12.2.14：摘要改成已经执行一键随机、反联增强、收益上报。
//  12.2.13：滑屏分成上滑返回、关闭播完广告两部分。开关每次打开都是开，不记住。
//  12.2.12：上滑和返回按各自计时循环，中途不重算。返回后是主页就点视频。广告播完只点关闭。
//  12.2.11：滑屏和截屏右边对齐。
//  12.2.10：滑屏按钮挪到定向指纹旁边、截屏上面。
//  12.2.09：滑屏改成按钮，默认开。上滑 125–185 秒，返回 420–720 秒。
//  12.2.08：滑屏认播放页放宽。面板开着不计时，关掉后到点就动。
//  12.2.07：播放页自动上滑、偶尔下滑，并按间隔返回。测试间隔 10–20 秒。广告播完再关。
//  12.2.06：自检当场对照原来的回答、名单、交给极速的结果，对上才写成功。
//  12.2.05：系统来问已装 App 时按容器名单回答。微信、支付宝固定已装。
//  12.2.04：广告探测器来问时按名单回答。系统问过哪些 App 只记在自检里。
//  12.2.03：自检写出广告有没有来问已装 App，以及来问了几次。
//  12.2.02：每个容器一个路由器地址，跟 Wi-Fi 名字绑在一起。再点一键才换。
//  12.2.01：广告来问已装 App 时按容器名单回答。微信、支付宝固定已安装，其余主流 App 各容器抽一份。
//  12.1.02：电量开着按使用降、关掉按待机降，只降不升。充电状态固定报未充电。
//  12.1.01：内存、芯片族、机型另一条口、内核版本按当前机型对齐，自检能看原始和当前。
//  11.29.15：截屏写入相册，不记编号，不删除。
//  11.29.14：截屏只截当前页面，不进相册，不记编号，不删除。
//  11.29.13：在这张照片自己的相册库里，把它标进最近删除。
//  11.29.12：打开相册库，按编号把刚截的那张送进最近删除。
//  11.29.11：按手动删除那条路删掉刚截的照片，不再申请允许。
//  11.29.10：改用相册内部删除，不再走会弹框的删除接口。
//  11.29.09：截图只保存，不再让系统相册删除，避免弹出删除框。
//  11.29.08：直接拦住系统删除框，不让它出现。
//  11.29.07：删除时不弹出系统框，后台删掉刚截的那张。
//  11.29.06：系统删除框出来后自己点删除，点完就停。
//  11.29.05：截图成功后不再弹提示。相册里删除仍会由系统询问。
//  11.29.04：删除确认框自己点掉。点完就停，再点截屏才再来一轮。
//  11.29.03：截屏改截插件下面的页面。大约30秒后直接删除，不再询问。
//  11.29.02：截屏大约15秒后直接删除，不再询问。
//  11.29.01：主界面状态卡右侧增加截屏。点一下保存到相册，大约15秒后删除这张。
//  11.24.04：设备标识总开关和五个子项默认保持关闭。总一键随机不打开、不重新生成。
//  11.24.03：随机机型去掉 8、X、XR、XS、12 mini、13 mini、SE 第三代和 Air，补上 iPhone 18 Pro、18 Pro Max。
//  11.24.02：橙色「总一键随机」放在一键基础上面。一次换基础参数、高级身份，并打开设备标识。
//    红、绿、蓝三个一键随机仍单独可点。反关联项、诊断自检、恢复安全、设备标识排成两行。
//  11.24.01：设备标识(CUID) 开关放进极速自己的面板。注入 dylib 后直接打开，不用再装管理器 deb。
//  10.27.04：CUID 隔离改为 X 面板单独控制。M 一键基础不再自动开 cuidIsolation（默认关、
//    不删 CUID 锁）；X 面板新增「设备标识(CUID)」页面：一个总开关 + 5 个子开关
//    （cuid/iid/mtjNewCuid/ppaCuid/utdid，未写默认全开）。物理重置按子项删共享存储：
//    主 CUID/IID 任一开删 CUID 组（物理绑定一起重生）、UTDID 开删 org.OpenUDID、
//    统计 CUID 走剪贴板、PPA 运行时。自检零段显示总开关与各子项状态。
//  10.27.03：把 CUID 五件套容器隔离（cuid/iid/mtjNewCuid/ppaCuid/utdid 的重生/锁定/
//    MTJ 剪贴板清理/isDeviceCloned）从「百度身份参数」总开关拆出，独立成基础组开关
//    「设备标识(CUID)隔离」(cuidIsolation)。默认关、仅一键基础显式打开、恢复安全关；
//    其余百度身份项（di/DVIF/UA/IDFV/登录设备信息）仍跟随 spoofBaiduSDK，两者解耦。
//  10.27.02：补 10.27.01 残留——BaiduMTJNewCUID（统计 CUID）不走钥匙串，存于 named
//    UIPasteboard（com.baidu.mtj.pasteboard.cuid，系统级、跨 Crane 容器共享），所以清
//    钥匙串后它仍是旧值。hook 首次捕获 mtjNewCuid 前先清空该剪贴板，原 IMP 读空后回退
//    取 BaiduMtjCuidSDK.cuid（本容器已换新的主 CUID）并自然写回，从而重生为新值再锁定。
//  10.27.01：修复主 CUID 从未被随机的根因。新容器/新随机首次启动用 SecItemDelete
//    物理清空共享钥匙串 CUID 组（B83JBVZ6M5.com.baidu.baidumobile.cuid，含 seedid），
//    让 SDK 自然重新生成合法 51 位 CUID；hook 7.17.0 真实类（BBACuidSDK /
//    BaiduMtjCuidSDK / BaiduMTJNewCUID / PPACUID / UTDIDMain），首次取 SDK 新值后
//    锁定到容器 Documents/bds_cuid_lock.plist；isDeviceCloned 固定 NO。自检新增"零"段。
//  10.26.01：自检新增「设备标识实测（只读）」面板。反射枚举并真实调用
//    BBACuidSDK / BaiduMobStat / UTDIDMain 等只读方法，显示真实 CUID 明文与长度
//    （合法 CUID 长度=51、无空格），不 hook、不改任何返回值，用于抓真实 CUID 结构。
//  10.18.05：UDID 只替换百度自己的读取方法，不钩系统钥匙串。
//  10.18.02：每个容器记住自己的 UDID，显示在主界面。不写进共享钥匙串。
//  10.18.01：删掉仅走代理网。代理检测隐藏仍单独保留，不跟 L2TP 绑在一起。
//  9.28-03：一键随机后重启保留参数；已随机配置不再被旧升级清开关/改机型。
//  9.28-02：一键基础打开基础 6 项、高级前 3 项、反关联前 12 项。
//  9.25-01：未点一键基础/一键高级前不写配置，也不套用默认机型。
//  9.23-02：网页标识里的 CPU iPhone OS 15_4_1 改成配置系统（16.3 → 16_3）。
//    只改这一处。不改整段 UA，不改 P2 后缀，不改 query 营销名，不改 di 格子。
//  9.23-01：加密前 di 的空格也写入。[3] PhoneModel = hw.machine，
//    [4] SystemVersion = 配置系统，[27] device_name = deviceModel（单词 iPhone）。
//    9.22-05 只在 [3]/[4] 已有字时改写，极速 6.59 这三格是空的，原样加密后列表为未知。
//    不改 query 里的营销名。
//  9.22-05：DVIF 写入 NSHTTPCookieStorage / WK cookie / ssologin Cookie 头；
//    uname.machine 跟随 spoofSysctl 的 hw.machine。不改 UA。
//    不恢复 extraQueryParams/loadLogin/copyClassList。
//  9.22-04：ssologin / 短信建档 URL 补上 SAPI 加密 di（deviceInfoForLogin）。
//    9.22-03 只写了 query 的 PhoneModel/device_name，线上已证实发出去了，Passport 建档不认。
//    不改 UA、uname；不恢复 extraQueryParams/loadLogin/copyClassList。
//  9.22-03：点「其他登录方式」闪退修复。去掉未验签的 extraQueryParams/loadLogin、
//    dyld 里扫完全部类。只改 NSURLSession 的 ssologin/短信 URL 和已核实的 SAPI 机型出口。
//  9.22-02：微信 ssologin / 短信建档发出去前写入 Passport 机型。
//    device_name = 营销名（iPhone 16）；PhoneModel = hw.machine（iPhone17,3）。
//    不改 UA、不 hook uname。已登录号的设备列表不会变，须新容器新微信验证。
//  9.22-01：SE2 纳入随机；16.7.15/16.7.16 仅 iPhone 8/X；卍解「当前」跟随 Crane 设为默认的容器，回到前台自动刷新。
//    三组随机互不改写；20 个常规开关首次初始化开启，保留已保存的手动选择。
//    修复 UA 缓存短串、Push device_name 字段和独立屏幕元数据。
//    反越狱检测的底层实现保持 1.8.1 原样，相关排查暂停。
//  1.8.1：
//    V. 基础与高级功能默认关闭；高级身份随机仍保持独立、手动触发。
//    W. 基础随机会开启基础 6 项和常规高级功能，并按当前 Crane 容器持久保存。
//    X. Keychain/App Group/WebKit Cookie/User-Agent 集中到兼容风险测试页面手动控制。
//  1.8.0：
//    S. 兼容/扩展随机池合并为统一 10 款机型，不再区分随机模式；SE2 不参与随机。
//    T. 移除照片权限 Hook；相机权限继续不做 Hook，保留通讯录/日历保护。
//    U. 基础功能 6 个开关继续默认开启，一键基础随机后仍保持开启。
//  1.7.8：
//    R. 发布版本号升级；功能与 1.7.4 保持一致。
//  1.7.4：
//    Q. 反关联增强第二批：
//       - statfs/statvfs 磁盘剩余空间伪装（C 层兜底）
//       - dlopen/dlopen_preflight 反检测（越狱库路径返回 NULL）
//       - iCloud 容器隔离（URLForUbiquityContainerIdentifier 返回 nil）
//       - 通讯录/日历/照片权限返回拒绝（1.8.0 已移除照片 Hook）
//       - WebKit Cookie 过滤（过滤百度域名设备标识 Cookie，保留登录态）
//  1.7.3：
//    P. 反关联增强（独立二级页面）：
//       - WiFi SSID/BSSID 隐藏（CNCopyCurrentNetworkInfo fishhook）
//       - 本地 IP 隐藏（getifaddrs fishhook，清空 en0 地址）
//       - App Group 共享容器隔离（拦截 baidu group identifier）
//       - 剪贴板保护（UIPasteboard 读取返回空）
//       - 系统启动时间随机化（kern.boottime sysctl）
//       - CPU 参数伪装（hw.ncpu/hw.physicalcpu sysctl）
//       - 定位保护（CLLocationManager 返回拒绝/nil）
//       - 代理/VPN 检测绕过（CFNetworkCopySystemProxySettings / SCDynamicStoreCopyProxies）
//  1.7.2：
//    M. 机型随机增加兼容/扩展两种范围，默认兼容模式
//    N. IDFA 遵循真实 ATT 授权；UA 默认透传；Keychain 默认关闭
//    O. API 返回值与 Hook 统计拆分，自检支持复制确认和 TXT 分享
//  1.7.1：
//    K. 公开 API 自检增加进程内 hook 命中/透传/修改统计与最近状态
//    L. 诊断计数使用纯原子操作，C/dyld hook 内不调用 Objective-C
//  1.7.0：
//    H. 主面板精简，基础/高级功能改为独立二级页面
//    I. 基础随机与高级身份随机彻底分离
//    J. 悬浮按钮自动贴边，静置 5 秒后收成半透明把手
//  1.6.2：
//    G. 整套随机保留本机真实屏幕尺寸，避免 UIScreen hook 导致界面缩放
//  1.6.1：
//    E. 基础页面增加“一键随机整套设备参数”
//       （iPhone 8 至 iPhone 13 系列，含 SE2/SE3；iOS 15/16）
//    F. 基础功能默认开启；随机操作仅在手动点击时执行并持久保存
//  1.6.0：
//    A. iPhone 8 默认硬件参数（与 SE2 硬件一致）
//    B. _dyld_get_image_name 镜像名过滤（fishhook）
//    C. C 函数级文件检测 hook（stat/lstat/access/fopen/opendir，fishhook）
//    D. NSBundle 遍历过滤（allFrameworks/allBundles/loadedBundles）
//    C 函数 hook 全部使用 fishhook（GOT 替换），不使用 DYLD_INTERPOSE，
//    原始函数指针直接指向 libSystem 真实地址，结构上杜绝递归。
//    arm64 iOS 上 stat 已是 64 位 inode，不 hook stat64。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <AdSupport/AdSupport.h>
#import <CoreTelephony/CTTelephonyNetworkInfo.h>
#import <CoreTelephony/CTCarrier.h>
#import <Security/Security.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <sys/stat.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach-o/nlist.h>
#import <dlfcn.h>
#import <WebKit/WebKit.h>
#import <dirent.h>
#import <stdio.h>
#import <unistd.h>
#import <string.h>
#import <errno.h>
#import <stdlib.h>
#import <mach/mach_time.h>
#import <mach/mach.h>
#import <SystemConfiguration/CaptiveNetwork.h>
#import <SystemConfiguration/SystemConfiguration.h>
// IOKit 电源接口：电池的另一条读取路径。
// 注意：iOS SDK 里没有 IOKit/ps/IOPowerSources.h（那是 macOS 的头文件），
// 所以这里手写函数类型声明，并在下面用 dlsym 现取函数地址（类似 fishhook 的做法）。
// 字典键名直接用字面字符串，字面值与 IOPSKeys.h 的定义一致
// （"Current Capacity" / "Is Charging" / "Power Source State" 等）。
typedef CFTypeRef (*IOPSCopyFn)(void);
typedef CFArrayRef (*IOPSListFn)(CFTypeRef);
typedef CFDictionaryRef (*IOPSDescFn)(CFTypeRef, CFTypeRef);
#import <CoreLocation/CoreLocation.h>
#import <ifaddrs.h>
#import <net/if.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <net/if_dl.h>
#import <arpa/inet.h>
#import <sys/mount.h>
#import <sys/statvfs.h>
#import <dlfcn.h>
#import <Contacts/Contacts.h>
#import <EventKit/EventKit.h>
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <os/lock.h>
#import <math.h>
#import "Shared/BDSSettingsUI.h"

#pragma mark - 【零、基础框架】原子操作

#define BDS_ATOMIC_SET(var, val) __atomic_store_n(&(var), (val), __ATOMIC_RELEASE)
#define BDS_ATOMIC_GET(var) __atomic_load_n(&(var), __ATOMIC_ACQUIRE)

#pragma mark - 【零、基础框架】配置读写、默认值与版本迁移

static NSDictionary *g_config = nil;

// C hook 使用的全局开关（原子读写，constructor 中从配置设置）
static int g_enabledC = 0;
static int g_spoofSysctlC = 0;
static int g_bypassJailbreakC = 0;
static int g_spoofWiFiC = 0;
static int g_spoofLocalIPC = 0;
static int g_spoofProxyC = 0;
static int g_spoofBootTimeC = 0;
static int g_spoofCPUC = 0;
static int g_spoofStatfsC = 0;
static int g_spoofDlopenC = 0;

// C hook 使用的缓存伪造值（constructor 和 saveConfigValues 中更新）
static char g_hwMachine[32] = "iPhone14,6";
static char g_hwModel[32] = "D49AP";
static char g_kernOSVersion[16] = "19E258";
static char g_kernHostname[65] = "iPhone";
static char g_wifiSSID[64] = "";
static char g_wifiBSSID[18] = "";
static struct in_addr g_fakeLocalIPv4 = {0};
static int g_fakeLocalIPv4Ready = 0;

// 伪造的启动时间（constructor 中初始化为当前时间减去随机 1-7 天）
static struct timeval g_fakeBootTime = {0, 0};

// 当前机型池都是 6 核。芯片族按机型另填，0 表示这款还没有收录，不改真机值。
static int g_fakeNcpu = 6;
static int g_fakePhysicalCPU = 6;
static int g_fakeActiveCPU = 6;
static uint32_t g_fakeCPUFamily = 0;
static char g_cpuPlatform[16] = "";
static char g_kernOSRelease[32] = "";
static char g_unameVersion[160] = "";
static uint64_t g_fakeMemBytes = 4096ULL * 1024ULL * 1024ULL;
static int g_spoofMemC = 0;

// 磁盘大小（字节），C hook 使用，constructor 和 saveConfigValues 中更新
static long long g_fakeDiskSizeBytes = 64LL * 1024 * 1024 * 1024;

static inline long long bds_disk_size_get(void) {
    return __atomic_load_n(&g_fakeDiskSizeBytes, __ATOMIC_RELAXED);
}
static inline void bds_disk_size_set(long long v) {
    __atomic_store_n(&g_fakeDiskSizeBytes, v, __ATOMIC_RELAXED);
}

static NSDictionary *BDSDefaultConfig(void) {
    static NSDictionary *defaults;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        defaults = @{
            @"configVersion": @190,
            @"spoofBaiduTargeted": @NO,
            @"spoofBaiduTargetedSystem": @NO,
            @"spoofBaiduTargetedModel": @NO,
            @"spoofBaiduTargetedScreen": @NO,
            @"spoofBaiduTargetedUA": @NO,
            @"spoofBaiduTargetedPush": @NO,
            @"targetedDeviceProfileName": @"iPhone SE (3rd generation)",
            @"targetedSystemVersion": @"15.4.1",
            @"targetedSystemBuild": @"19E258",
            @"targetedHwMachine": @"iPhone14,6",
            @"targetedHwModel": @"D49AP",
            @"targetedScreenHwMachine": @"iPhone14,6",
            @"targetedScreenWidth": @375,
            @"targetedScreenHeight": @667,
            @"targetedScreenScale": @2,
            @"targetedNativeScreenWidth": @750,
            @"targetedNativeScreenHeight": @1334,
            @"targetedUASystemVersion": @"15.4.1",
            @"targetedUASystemBuild": @"19E258",
            @"targetedPushDeviceProfileName": @"iPhone SE (3rd generation)",
            @"targetedPushHwMachine": @"iPhone14,6",
            @"targetedPushHwModel": @"D49AP",
            @"targetedGeneratedAt": @0,
            @"enabled": @YES,
            @"spoofAdvertisingIdentifiers": @YES,
            @"spoofProcessHardware": @YES,
            @"spoofLocale": @YES,
            @"spoofCarrier": @YES,
            @"spoofScreen": @NO,
            @"spoofStorage": @YES,
            @"spoofBaiduSDK": @YES,
            @"spoofSysctl": @YES,
            @"spoofKeychain": @NO,
            @"spoofUserAgent": @NO,
            @"bypassJailbreakDetect": @NO,
            @"spoofWiFi": @YES,
            @"spoofLocalIP": @YES,
            @"spoofAppGroup": @NO,
            @"spoofPasteboard": @YES,
            @"spoofBootTime": @YES,
            @"spoofCPU": @YES,
            @"spoofLocation": @YES,
            @"spoofProxyDetection": @YES,
            @"spoofStatfs": @YES,
            @"spoofDlopen": @YES,
            @"spoofUbiquity": @YES,
            @"spoofPrivacyPermissions": @YES,
            @"spoofWebKitCookie": @NO,
            @"spoofBattery": @YES,
            @"blockStatCashTelemetry": @YES,
            @"blockLaunchTimeUpload": @YES,
            @"wifiSSID": @"",
            @"wifiBSSID": @"",
            // 内网地址。只有总一键才抽一个，写进这个容器。没抽过就仍返回空。
            @"localIP": @"",
            // 时区固定按内地。默认开启，与“语言与地区”一起生效。
            @"spoofTimeZone": @YES,
            @"localTimeZone": @"Asia/Shanghai",
            // 电池：每天第一次打开抽 40~90%。batterySecondsPerPct 是开着时每掉 1% 的秒数。
            // batteryIdleSecondsPerPct 是关掉时的秒数。batteryDayKey 记本地日历日。
            @"batteryBasePct": @0,
            @"batteryFloorPct": @25,
            @"batterySecondsPerPct": @0,
            @"batteryIdleSecondsPerPct": @0,
            @"batteryBaseTime": @0,
            @"batteryLastMilli": @0,
            @"batteryLastTime": @0,
            @"batteryDayKey": @"",
            @"bootTimeOffsetSeconds": @0,
            @"deviceProfileName": @"iPhone SE (3rd generation)",
            @"systemVersion": @"15.4.1",
            @"systemBuild": @"19E258",
            @"kernOSVersion": @"19E258",
            @"hwMachine": @"iPhone14,6",
            @"hwModel": @"D49AP",
            @"memorySize": @4096,
            @"diskSize": @64,
            @"floatingButtonSide": @"right",
            @"floatingButtonYPermille": @520,
            // 播放页自动滑屏。默认关，不跟总一键、一键基础打开。
            @"autoSwipe": @NO
        };
    });
    return defaults;
}

static NSString *configPath(void) {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"bdspoofer_config.plist"];
}

static NSString *cfgStr(NSString *key, NSString *def) {
    NSString *v = g_config[key];
    return (v && [v isKindOfClass:[NSString class]]) ? v : def;
}
static BOOL cfgBool(NSString *key, BOOL def) {
    NSNumber *v = g_config[key];
    return v ? [v boolValue] : def;
}
static NSInteger cfgInt(NSString *key, NSInteger def) {
    NSNumber *v = g_config[key];
    return v ? [v integerValue] : def;
}

// 金额统计上报拦截的运行期开关查询：每次请求都读一次，关掉立即生效。
static BOOL BDSCashTelemetrySwitchEnabled(void) {
    return cfgBool(@"blockStatCashTelemetry", YES);
}
static BOOL BDSHasEnabledCHookFeature(void) {
    return cfgBool(@"spoofSysctl", NO) ||
           cfgBool(@"spoofKeychain", NO) ||
           cfgBool(@"bypassJailbreakDetect", NO) ||
           cfgBool(@"spoofWiFi", NO) ||
           cfgBool(@"spoofLocalIP", NO) ||
           cfgBool(@"spoofBootTime", NO) ||
           cfgBool(@"spoofCPU", NO) ||
           cfgBool(@"spoofProcessHardware", NO) ||
           cfgBool(@"spoofProxyDetection", YES) ||
           cfgBool(@"spoofStatfs", NO) ||
           cfgBool(@"spoofDlopen", NO);
}

// ---- 开机时长偏移 ----
//
// 目的：让 App 看到的"系统已运行时长"落在真实 iPhone 的常见分布里，
// 而不是让一批设备全挤在一个窄区间（原先固定 1~8 天，区间太窄）。
//
// 真实分布（经验）：多数设备 6~30 天，其次 30~60 天，少数长期不重启。
// 故按权重抽取，而非均匀分布 —— 均匀分布在两端都不自然。
//
// 注意：本偏移是加法。假 uptime = 真 uptime + 偏移。
// 设备若刚重启过（真 uptime 仅几小时），偏移本身就等于假 uptime，
// 所以偏移区间必须直接落在目标区间上。
static NSInteger BDSRandomBootOffsetSeconds(void) {
    // {下限天数, 上限天数, 权重}
    static const int ranges[4][3] = {
        {6,   30,  40},
        {30,  60,  30},
        {60,  120, 20},
        {120, 180, 10},
    };
    int total = 0;
    for (int i = 0; i < 4; i++) total += ranges[i][2];
    int pick = (int)arc4random_uniform((uint32_t)total);
    int acc = 0, lo = 6, hi = 30;
    for (int i = 0; i < 4; i++) {
        acc += ranges[i][2];
        if (pick < acc) { lo = ranges[i][0]; hi = ranges[i][1]; break; }
    }
    uint32_t span = (uint32_t)(hi - lo) * 86400u;
    return (NSInteger)((uint32_t)lo * 86400u +
                       (span ? arc4random_uniform(span) : 0));
}

// 偏移是否在合理区间（1 天 ~ 365 天）
static BOOL BDSBootOffsetSane(NSInteger v) {
    return v >= 86400 && v <= 365 * 86400;
}

// 下面几个辅助函数需要原版 sysctlbyname（定义在文件后部的 fishhook 段）
static int (*orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t);

// 开机时间伪装：缓存。钩子函数里只做加法，不读配置、不加锁。
static double g_bootOffsetSeconds = 0;    // 配置里的偏移（天→秒）
static double g_lastRealUptime = 0;       // 最近一次真实 systemUptime
static double g_realSystemUptime = 0;     // 真实"清醒时长"，启动时取一次
static double g_uptimeAddOffset = 0;      // 加到清醒时长上的偏移，使两条路一致

// NSProcessInfo.systemUptime 用的是 mach_absolute_time，语义是"设备清醒时长"，
// 设备休眠时不走；而 (当前时间 − 开机时刻) 是"墙钟时长"。两者天然差一个累计休眠时长。
// 自检面板实测：墙钟 58 天 21 小时，清醒 37 天 17 小时，差 21 天 4 小时 —— 就是休眠时间。
// 因此不能用同一个 offset 同时套两条路，必须按清醒时长的口径反推。
// 真清醒时长（不经任何钩子）：mach_absolute_time / timebase
static void bds_mach_timebase(double *numer, double *denom) {
    mach_timebase_info_data_t tb = {0, 0};
    if (mach_timebase_info(&tb) != KERN_SUCCESS || tb.denom == 0) {
        *numer = 1; *denom = 1;
    } else {
        *numer = (double)tb.numer; *denom = (double)tb.denom;
    }
}

static double bds_real_awake_uptime(void) {
    double n = 1, d = 1;
    bds_mach_timebase(&n, &d);
    uint64_t ticks = mach_absolute_time();
    return ((double)ticks * n / d) / 1e9;
}

static double bds_wall_uptime_now(void) {
    struct timeval bt = {0, 0};
    size_t len = sizeof(bt);
    int (*rawSysctl)(const char *, void *, size_t *, void *, size_t) =
        orig_sysctlbyname ? orig_sysctlbyname : sysctlbyname;
    if (rawSysctl("kern.boottime", &bt, &len, NULL, 0) == 0 && bt.tv_sec > 0) {
        return NSDate.date.timeIntervalSince1970 - (NSTimeInterval)bt.tv_sec;
    }
    return 0;
}

// 一致性检查（真检查，不是恒等式）：
//   App 从 NSProcessInfo.systemUptime 读到的值，应当等于
//   「当前时间 − 假开机时刻」。这两个是真独立的两个量：
//     左边来自 mach 计时器 + 钩子加的偏移；
//     右边来自我们写回 kern.boottime 的那个时间戳。
//   两者对得上，才算两条路真正一致。
//
// 返回：>=0 为两者的绝对差（秒）；<0 表示条件不足无法比较（返回 -(原因码)）
static double bds_boot_consistency_delta(NSTimeInterval *outFakeUp,
                                         NSTimeInterval *outFromBoot) {
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSTimeInterval fakeUp = NSProcessInfo.processInfo.systemUptime;   // 走钩子
    if (outFakeUp) *outFakeUp = fakeUp;

    // 这里必须走「正常路径」而不是原函数：
    // 要检验的是"App 自己用开机时刻算出来的运行时长"与"我们报给它的运行时长"是否一致，
    // 所以两边都得是 App 实际会看到的值（即被钩过的）。
    // 原先误用 orig_sysctlbyname 故意绕过钩子，导致拿真开机时刻和假运行时长比，
    // 差值恒等于配置偏移（实测 22.3 天）。
    struct timeval bt = {0, 0};
    size_t len = sizeof(bt);
    if (sysctlbyname("kern.boottime", &bt, &len, NULL, 0) != 0 || bt.tv_sec <= 0) return -1;

    NSTimeInterval fromBoot = now - (NSTimeInterval)bt.tv_sec;
    if (outFromBoot) *outFromBoot = fromBoot;
    return fabs(fakeUp - fromBoot);
}

static int bds_darwin_major(const char *iosVersion) {
    int major = 0;
    if (!iosVersion || sscanf(iosVersion, "%d", &major) != 1) return 0;
    if (major >= 15 && major <= 18) return major + 6;
    if (major == 26) return 25;
    if (major == 27) return 26;
    return 0;
}

static void bds_apply_machine_chip(const char *machine) {
    g_fakeCPUFamily = 0;
    g_cpuPlatform[0] = '\0';
    const char *platform = NULL;
    if (!machine || !machine[0]) return;
    if (strncmp(machine, "iPhone12,", 9) == 0) {
        g_fakeCPUFamily = 0x462504d2u; platform = "T8030";
    } else if (strncmp(machine, "iPhone13,", 9) == 0) {
        g_fakeCPUFamily = 0x1b588bb3u; platform = "T8101";
    } else if (strncmp(machine, "iPhone14,", 9) == 0) {
        g_fakeCPUFamily = 0xda33d83du; platform = "T8110";
    } else if (strncmp(machine, "iPhone15,", 9) == 0) {
        g_fakeCPUFamily = 0x8765edeau; platform = "T8120";
    } else if (strncmp(machine, "iPhone16,", 9) == 0) {
        g_fakeCPUFamily = 0x2876f5b5u; platform = "T8130";
    } else if (strncmp(machine, "iPhone17,1", 10) == 0 || strncmp(machine, "iPhone17,2", 10) == 0) {
        g_fakeCPUFamily = 0x75d4acb9u; platform = "T8142";
    } else if (strncmp(machine, "iPhone17,", 9) == 0) {
        g_fakeCPUFamily = 0x204526d0u; platform = "T8140";
    }
    if (platform) snprintf(g_cpuPlatform, sizeof(g_cpuPlatform), "%s", platform);
}

static int bds_private_ipv4(const char *text, struct in_addr *out) {
    struct in_addr addr;
    if (!text || !text[0] || inet_pton(AF_INET, text, &addr) != 1) return 0;
    uint32_t v = ntohl(addr.s_addr);
    unsigned a = (v >> 24) & 0xffu;
    unsigned b = (v >> 16) & 0xffu;
    unsigned d = v & 0xffu;
    if (d == 0 || d == 255) return 0;
    if (!(a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168))) return 0;
    if (out) *out = addr;
    return 1;
}

static void bds_update_c_cache(void) {
    NSString *v;
    v = cfgStr(@"hwMachine", @"iPhone14,6");
    snprintf(g_hwMachine, sizeof(g_hwMachine), "%s", v.UTF8String);
    bds_apply_machine_chip(g_hwMachine);
    v = cfgStr(@"hwModel", @"D49AP");
    snprintf(g_hwModel, sizeof(g_hwModel), "%s", v.UTF8String);
    g_fakeMemBytes = (uint64_t)cfgInt(@"memorySize", 4096) * 1024ULL * 1024ULL;
    int darwin = bds_darwin_major(cfgStr(@"systemVersion", @"15.4.1").UTF8String);
    if (darwin > 0) {
        snprintf(g_kernOSRelease, sizeof(g_kernOSRelease), "%d.0.0", darwin);
        if (g_cpuPlatform[0]) {
            snprintf(g_unameVersion, sizeof(g_unameVersion),
                     "Darwin Kernel Version %d.0.0: root:xnu/RELEASE_ARM64_%s", darwin, g_cpuPlatform);
        } else {
            snprintf(g_unameVersion, sizeof(g_unameVersion),
                     "Darwin Kernel Version %d.0.0: root:xnu/RELEASE_ARM64", darwin);
        }
    } else {
        g_kernOSRelease[0] = '\0';
        g_unameVersion[0] = '\0';
    }
    v = cfgStr(@"kernOSVersion", @"19E258");
    snprintf(g_kernOSVersion, sizeof(g_kernOSVersion), "%s", v.UTF8String);
    v = cfgStr(@"kernHostname", @"iPhone");
    snprintf(g_kernHostname, sizeof(g_kernHostname), "%s", v.UTF8String);
    v = cfgStr(@"wifiSSID", @"");
    const char *wifiUTF8 = v.UTF8String;
    size_t wifiLength = wifiUTF8 ? strlen(wifiUTF8) : 0;
    if (!wifiUTF8 || wifiLength >= sizeof(g_wifiSSID)) {
        g_wifiSSID[0] = '\0';
    } else {
        memcpy(g_wifiSSID, wifiUTF8, wifiLength + 1);
    }
    v = cfgStr(@"wifiBSSID", @"");
    if (BDSBSSIDLooksReal(v)) {
        snprintf(g_wifiBSSID, sizeof(g_wifiBSSID), "%s", v.UTF8String);
    } else {
        g_wifiBSSID[0] = '\0';
    }
    g_fakeLocalIPv4Ready = 0;
    v = cfgStr(@"localIP", @"");
    if (cfgBool(@"spoofLocalIP", NO) && bds_private_ipv4(v.UTF8String, &g_fakeLocalIPv4)) {
        g_fakeLocalIPv4Ready = 1;
    }
    bds_disk_size_set((long long)cfgInt(@"diskSize", 64) * 1024LL * 1024LL * 1024LL);
}

static void (*bds_push_cash_switch)(BOOL on) = NULL;

static void bds_sync_c_switches(void) {
    // C 层 Hook 属于高级功能，不能被基础总开关 enabled 一并关闭。
    BDS_ATOMIC_SET(g_enabledC, BDSHasEnabledCHookFeature() ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofSysctlC, cfgBool(@"spoofSysctl", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_bypassJailbreakC, cfgBool(@"bypassJailbreakDetect", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofWiFiC, cfgBool(@"spoofWiFi", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofLocalIPC, cfgBool(@"spoofLocalIP", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofProxyC, cfgBool(@"spoofProxyDetection", YES) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofBootTimeC, cfgBool(@"spoofBootTime", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofCPUC, cfgBool(@"spoofCPU", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofMemC, (cfgBool(@"enabled", NO) && cfgBool(@"spoofProcessHardware", NO)) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofStatfsC, cfgBool(@"spoofStatfs", NO) ? 1 : 0);
    BDS_ATOMIC_SET(g_spoofDlopenC, cfgBool(@"spoofDlopen", NO) ? 1 : 0);
}

static void bds_refresh_boot_time_cache(void) {
    if (!BDS_ATOMIC_GET(g_spoofBootTimeC) || g_fakeBootTime.tv_sec == 0) return;
    NSInteger offsetSeconds = cfgInt(@"bootTimeOffsetSeconds", 0);
    if (!BDSBootOffsetSane(offsetSeconds) || (double)offsetSeconds == g_bootOffsetSeconds) return;
    g_bootOffsetSeconds = (double)offsetSeconds;
    NSTimeInterval realAwake = bds_real_awake_uptime();
    g_realSystemUptime = realAwake;
    NSTimeInterval wantFake = bds_wall_uptime_now() + (double)offsetSeconds;
    g_uptimeAddOffset = wantFake - realAwake;
    struct timeval realBootTime = {0, 0};
    size_t realBootTimeLength = sizeof(realBootTime);
    if (!orig_sysctlbyname ||
        orig_sysctlbyname("kern.boottime", &realBootTime, &realBootTimeLength, NULL, 0) != 0) {
        gettimeofday(&realBootTime, NULL);
    }
    g_fakeBootTime = realBootTime;
    g_fakeBootTime.tv_sec -= offsetSeconds;
}

static void loadConfig() {
    NSString *p1 = configPath();
    if (![[NSFileManager defaultManager] fileExistsAtPath:p1]) {
        // 全新容器、从没点过一键随机：只补纯拦截开关 blockLaunchTimeUpload=YES，
        // 其他开关保持关（用户策略）。cfgBool 默认值也兜底 YES，这里只是让 UI 显示开。
        g_config = @{@"blockLaunchTimeUpload": @YES,
                     @"blockStatCashTelemetry": @YES, @"cashBlockDefault192": @YES,
                     @"cuidOff112404": @YES,
                     @"spoofProxyDetection": @YES, @"proxyHideDefaultOn": @YES,
                     @"spoofBootTime": @YES, @"spoofCPU": @YES};
        bds_update_c_cache();
        bds_sync_c_switches();
        if (bds_push_cash_switch && [NSThread isMainThread]) {
            bds_push_cash_switch(cfgBool(@"blockStatCashTelemetry", YES));
        }
        return;
    }
    NSDictionary *loaded = [NSDictionary dictionaryWithContentsOfFile:p1];
    NSMutableDictionary *merged = [BDSDefaultConfig() mutableCopy];
    if (loaded) [merged addEntriesFromDictionary:loaded];
    NSInteger ver = [loaded[@"configVersion"] integerValue];
    // 已点过一键随机：保留文件里的机型和开关，不要当旧配置升级清掉。
    BOOL preserveUserRandom = BDSRandomModeWasRun(loaded, @"basic") || BDSRandomModeWasRun(loaded, @"advanced");
    if (preserveUserRandom && ver < 187) {
        ver = 187;
        merged[@"configVersion"] = @187;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 150) {
        [merged addEntriesFromDictionary:@{
            @"configVersion": @150,
            @"enabled": @YES,
            @"spoofBaiduSDK": @YES,
            @"spoofSysctl": @NO,
            @"spoofKeychain": @YES,
            @"spoofUserAgent": @YES,
            // 10.01.01 起策略为默认关闭：这里同步改成 @NO，避免后续迁移链把它带成开的。
            // （v189 迁移还会兜底强制关一次。）
            @"bypassJailbreakDetect": @NO
        }];
    }
    if (ver < 160) {
        [merged addEntriesFromDictionary:@{
            @"configVersion": @160,
            @"spoofSysctl": @YES,
            @"systemVersion": @"15.7.1",
            @"systemBuild": @"19H117",
            @"hwMachine": @"iPhone10,1",
            @"hwModel": @"D20AP",
            @"kernOSVersion": @"19H117",
            @"screenWidth": @375,
            @"screenHeight": @667,
            @"screenScale": @2,
            @"memorySize": @2048,
            @"diskSize": @64
        }];
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 161) {
        // 1.6.1 只迁移基础功能开关；高级功能保持 1.6.0 的已有状态。
        [merged addEntriesFromDictionary:@{
            @"configVersion": @161,
            @"enabled": @YES,
            @"spoofAdvertisingIdentifiers": @YES,
            @"spoofProcessHardware": @YES,
            @"spoofLocale": @YES,
            @"spoofCarrier": @YES,
            @"spoofScreen": @NO,
            @"spoofStorage": @YES
        }];
        if (!loaded[@"nativeScreenWidth"]) merged[@"nativeScreenWidth"] = @750;
        if (!loaded[@"nativeScreenHeight"]) merged[@"nativeScreenHeight"] = @1334;
        if (!loaded[@"deviceProfileName"]) merged[@"deviceProfileName"] = @"iPhone 8";
        // 修正旧默认值中 15.7.1 与 15.7.3 Build 混用的问题，不覆盖用户自定义组合。
        if ([merged[@"systemVersion"] isEqualToString:@"15.7.1"] &&
            [merged[@"systemBuild"] isEqualToString:@"19H307"]) {
            merged[@"systemBuild"] = @"19H117";
            if ([merged[@"kernOSVersion"] isEqualToString:@"19H307"]) {
                merged[@"kernOSVersion"] = @"19H117";
            }
        }
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 162) {
        // UIScreen 会直接影响真实界面布局；升级后默认关闭并保留本机屏幕。
        merged[@"configVersion"] = @162;
        merged[@"spoofScreen"] = @NO;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 170) {
        merged[@"configVersion"] = @170;
        if (!loaded[@"floatingButtonSide"]) merged[@"floatingButtonSide"] = @"right";
        if (!loaded[@"floatingButtonYPermille"]) merged[@"floatingButtonYPermille"] = @520;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 171) {
        // 1.7.1 仅增加内存中的诊断计数，不改变用户现有功能和参数。
        merged[@"configVersion"] = @171;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 172) {
        // 1.7.2 迁移到一致性优先的默认值；保留其他现有参数。
        merged[@"configVersion"] = @172;
        merged[@"deviceRandomMode"] = @"compatible";
        merged[@"spoofKeychain"] = @NO;
        merged[@"spoofUserAgent"] = @NO;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 173) {
        // 1.7.3 新功能默认开启；只补齐旧配置缺失的键，
        // 不覆盖用户已经明确保存的开关选择。
        merged[@"configVersion"] = @173;
        NSArray<NSString *> *newSwitches = @[
            @"spoofWiFi", @"spoofLocalIP", @"spoofAppGroup", @"spoofPasteboard",
            @"spoofBootTime", @"spoofCPU", @"spoofLocation", @"spoofProxyDetection"
        ];
        for (NSString *key in newSwitches) {
            if (!loaded[key]) merged[key] = @YES;
        }
        if (!loaded[@"wifiSSID"]) merged[@"wifiSSID"] = @"";
        if (!loaded[@"bootTimeOffsetSeconds"]) merged[@"bootTimeOffsetSeconds"] = @0;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 178) {
        // 1.7.8 版本基线：包含 1.7.4 反关联增强第二批的默认开关
        merged[@"configVersion"] = @178;
        NSArray<NSString *> *newSwitches = @[
            @"spoofStatfs", @"spoofDlopen", @"spoofUbiquity",
            @"spoofPrivacyPermissions", @"spoofWebKitCookie", @"spoofBattery"
        ];
        for (NSString *key in newSwitches) {
            if (!loaded[key]) merged[key] = @YES;
        }
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 180) {
        // 1.8.0 合并机型随机池；旧的 compatible/extended 选择不再使用。
        merged[@"configVersion"] = @180;
        [merged removeObjectForKey:@"deviceRandomMode"];
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 181) {
        // 1.8.1：每个 App/Crane 数据容器首次升级时关闭基础和高级功能。
        // 已保存参数保持不变；基础随机只负责开启常规项，风险测试项继续手动控制。
        [merged addEntriesFromDictionary:@{
            @"configVersion": @181,
            @"enabled": @NO,
            @"spoofAdvertisingIdentifiers": @NO,
            @"spoofProcessHardware": @NO,
            @"spoofLocale": @NO,
            @"spoofCarrier": @NO,
            @"spoofScreen": @NO,
            @"spoofStorage": @NO,
            @"spoofBaiduSDK": @NO,
            @"spoofSysctl": @NO,
            @"spoofKeychain": @NO,
            @"spoofUserAgent": @NO,
            @"bypassJailbreakDetect": @NO,
            @"spoofWiFi": @NO,
            @"spoofLocalIP": @NO,
            @"spoofAppGroup": @NO,
            @"spoofPasteboard": @NO,
            @"spoofBootTime": @NO,
            @"spoofCPU": @NO,
            @"spoofLocation": @NO,
            @"spoofProxyDetection": @NO,
            @"spoofStatfs": @NO,
            @"spoofDlopen": @NO,
            @"spoofUbiquity": @NO,
            @"spoofPrivacyPermissions": @NO,
            @"spoofWebKitCookie": @NO,
            @"spoofBattery": @NO
        }];
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 182) {
        // 1.9.0：新增百度定向指纹开关，默认开启；只补齐缺失键，不覆盖用户已保存选择。
        merged[@"configVersion"] = @182;
        if (!loaded[@"spoofBaiduTargeted"]) merged[@"spoofBaiduTargeted"] = @NO;
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 183) {
        // 1.9.0：把百度定向指纹拆成 6 个独立子开关。升级时默认全开，保持旧版行为。
        merged[@"configVersion"] = @183;
        NSArray<NSString *> *targetedSwitches = @[
            @"spoofBaiduTargetedSystem", @"spoofBaiduTargetedModel",
            @"spoofBaiduTargetedScreen", @"spoofBaiduTargetedUA",
            @"spoofBaiduTargetedPush"
        ];
        for (NSString *key in targetedSwitches) {
            if (!loaded[key]) merged[key] = @YES;
        }
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 184) {
        // 定向指纹使用独立机型/iOS/屏幕参数仓库；升级时只复制一次当前基础参数，之后互不覆盖。
        merged[@"configVersion"] = @184;
        NSDictionary<NSString *, NSString *> *copies = @{
            @"targetedDeviceProfileName": @"deviceProfileName",
            @"targetedSystemVersion": @"systemVersion",
            @"targetedSystemBuild": @"systemBuild",
            @"targetedHwMachine": @"hwMachine",
            @"targetedHwModel": @"hwModel",
            @"targetedScreenWidth": @"screenWidth",
            @"targetedScreenHeight": @"screenHeight",
            @"targetedScreenScale": @"screenScale",
            @"targetedNativeScreenWidth": @"nativeScreenWidth",
            @"targetedNativeScreenHeight": @"nativeScreenHeight"
        };
        [copies enumerateKeysAndObjectsUsingBlock:^(NSString *targetKey, NSString *sourceKey, BOOL *stop) {
            (void)stop;
            if (!loaded[targetKey] && merged[sourceKey]) merged[targetKey] = merged[sourceKey];
        }];
        if (!loaded[@"targetedGeneratedAt"]) merged[@"targetedGeneratedAt"] = @0;
        [merged removeObjectForKey:@"spoofBaiduTargetedIDFV"];
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 185) {
        // 定向子项改为“先选择、再随机”：升级时全部关闭，避免旧配置显示开启却未被用户选中。
        merged[@"configVersion"] = @185;
        merged[@"spoofBaiduTargeted"] = @NO;
        merged[@"spoofBaiduTargetedSystem"] = @NO;
        merged[@"spoofBaiduTargetedModel"] = @NO;
        merged[@"spoofBaiduTargetedScreen"] = @NO;
        merged[@"spoofBaiduTargetedUA"] = @NO;
        merged[@"spoofBaiduTargetedPush"] = @NO;
        if (!loaded[@"targetedUASystemVersion"]) merged[@"targetedUASystemVersion"] = merged[@"targetedSystemVersion"] ?: @"15.4.1";
        if (!loaded[@"targetedUASystemBuild"]) merged[@"targetedUASystemBuild"] = merged[@"targetedSystemBuild"] ?: @"19E258";
        if (!loaded[@"targetedPushDeviceProfileName"]) merged[@"targetedPushDeviceProfileName"] = merged[@"targetedDeviceProfileName"] ?: @"iPhone SE (3rd generation)";
        if (!loaded[@"targetedPushHwMachine"]) merged[@"targetedPushHwMachine"] = merged[@"targetedHwMachine"] ?: @"iPhone14,6";
        if (!loaded[@"targetedPushHwModel"]) merged[@"targetedPushHwModel"] = merged[@"targetedHwModel"] ?: @"D49AP";
        [merged writeToFile:p1 atomically:YES];
    }
    if (ver < 187 || loaded[@"spoofStatCash"]) {
        // 1.8.1 UI1.2：旧试验键不继承；已处高版本时不得把版本号按回 187。
        if (ver < 187) merged[@"configVersion"] = @187;
        if (!loaded[@"blockStatCashTelemetry"] && [loaded[@"cashBlockDefault192"] boolValue]) {
            merged[@"blockStatCashTelemetry"] = @NO;
        }
        [merged removeObjectForKey:@"spoofStatCash"];
        [merged writeToFile:p1 atomically:YES];
    }
    BDSApplyInitialDefaults(merged, loaded);
    // 注意顺序：迁移必须放在 BDSApplyInitialDefaults 之后。
    // 该函数按“常规开关默认开”重写所有常规键，而防越狱检测不在风险键名单里，
    // 写在它之前会被它设回 @YES（10.01.01 实测就是这个原因导致开关关不掉）。
    if (ver < 189) {
        // 10.01.01：防越狱检测改为默认关闭，一键基础 / 一键高级都不会打开它。
        // 老配置里这个键通常已存 @YES，光靠默认值救不了，必须强制写一次 @NO。
        // 用独立的版本号 189 是为了让已经处在 188 的配置也能被这次修正覆盖到，
        // 且只执行一次：之后用户在面板手动打开仍然有效。
        merged[@"bypassJailbreakDetect"] = @NO;
        merged[@"configVersion"] = @189;
        [merged writeToFile:p1 atomically:YES];
    } else if (ver < 190) {
        // 10.01.02：新增“拦截启动时间上报”。老配置磁盘上没有这个键，
        // BDSApplyInitialDefaults 只在内存里补 @YES，Crane 管理器读磁盘会显示关。
        // 这里强制写一次 @YES 并落盘，只执行一次；用户之后手动关仍然有效。
        merged[@"blockLaunchTimeUpload"] = @YES;
        merged[@"configVersion"] = @190;
        [merged writeToFile:p1 atomically:YES];
    }
    // 10.17.06：金额上报注入后默认开。只强制一次。
    // 老配置里这个键已经写成关，所以不能靠“没有键才补开”。
    // 之后手动关掉仍然有效；卍解把版本号写回 189 时，认这个标记，不再打开。
    if (![loaded[@"cashBlockDefault192"] boolValue]) {
        merged[@"blockStatCashTelemetry"] = @YES;
        merged[@"cashBlockDefault192"] = @YES;
        if ([merged[@"configVersion"] integerValue] < 192) merged[@"configVersion"] = @192;
        [merged writeToFile:p1 atomically:YES];
    }
    // 11.24.04：设备标识总开关和五个子项默认保持关闭。总一键不打开。已经打开过的，这次启动关掉一次。
    if (![loaded[@"cuidOff112404"] boolValue]) {
        merged[@"cuidIsolation"] = @NO;
        for (NSString *slot in BDSCuidSlotKeys()) merged[BDSCuidChildKeyForSlot(slot)] = @NO;
        merged[@"cuidOff112404"] = @YES;
        [merged writeToFile:p1 atomically:YES];
    }
    // 代理检测隐藏：不随机也开着。老配置里写成关的，补开一次并落盘。
    if (![loaded[@"proxyHideDefaultOn"] boolValue]) {
        BDSKeepProxyHideOn(merged, loaded);
        [merged writeToFile:p1 atomically:YES];
    }
    // 没点过一键基础：内存里关掉机型伪装和广告标识。启动时间和 CPU 保持默认开。不把默认 SE 写回文件。
    if (!BDSRandomModeWasRun(merged, @"basic")) {
        for (NSString *key in @[@"enabled", @"spoofAdvertisingIdentifiers", @"spoofProcessHardware", @"spoofStorage",
                                @"spoofSysctl", @"spoofCarrier",
                                @"spoofLocale", @"spoofBaiduSDK",
                                @"deviceProfileName", @"hwMachine", @"hwModel",
                                @"systemVersion", @"systemBuild", @"kernOSVersion",
                                @"deviceModel", @"marketingModel", @"deviceName",
                                @"kernHostname", @"memorySize", @"diskSize"]) {
            if ([key hasPrefix:@"spoof"] || [key isEqualToString:@"enabled"]) merged[key] = @NO;
            else [merged removeObjectForKey:key];
        }
        merged[@"spoofBootTime"] = @YES;
        merged[@"spoofCPU"] = @YES;
    }
    // 没点过一键高级：不使用启动时自动生成的五项身份。
    if (!BDSRandomModeWasRun(merged, @"advanced")) {
        for (NSString *key in @[@"idfa", @"idfv", @"deviceID", @"cuid", @"utdid"]) {
            [merged removeObjectForKey:key];
        }
    }
    [merged removeObjectForKey:@"autoSwipe"];
    g_config = [merged copy];
    bds_update_c_cache();
    bds_sync_c_switches();
    bds_refresh_boot_time_cache();
    if (bds_push_cash_switch && [NSThread isMainThread]) {
        bds_push_cash_switch(cfgBool(@"blockStatCashTelemetry", YES));
    }
}

static BOOL saveConfigValuesRemoving(NSDictionary *values, NSArray<NSString *> *removeKeys) {
    if (!values.count && !removeKeys.count) return NO;
    NSMutableDictionary *next = [g_config mutableCopy] ?: [NSMutableDictionary dictionary];
    if (values.count) [next addEntriesFromDictionary:values];
    for (NSString *key in removeKeys) [next removeObjectForKey:key];
    BOOL saved = [BDSConfigForPersistentStorage(next) writeToFile:configPath() atomically:YES];
    if (saved) {
        g_config = [next copy];
        bds_update_c_cache();
        bds_sync_c_switches();
        bds_refresh_boot_time_cache();
        if (values[@"blockStatCashTelemetry"] && bds_push_cash_switch) {
            bds_push_cash_switch([values[@"blockStatCashTelemetry"] boolValue]);
        }
    }
    return saved;
}

static BOOL saveConfigValues(NSDictionary *values) {
    return saveConfigValuesRemoving(values, nil);
}

#pragma mark - 【零、基础框架】只读诊断计数（按模块统计命中/放行/改写/拦截）

typedef NS_ENUM(int, BDSDiagState) {
    BDSDiagStateNever = 0,
    BDSDiagStatePassed = 1,
    BDSDiagStateChanged = 2,
    BDSDiagStateBlocked = 3
};

typedef struct {
    volatile uint64_t hits;
    volatile uint64_t passed;
    volatile uint64_t changed;
    volatile uint64_t blocked;
    volatile int lastState;
} BDSDiagCounter;

static BDSDiagCounter g_diagUIDevice;
static BDSDiagCounter g_diagIDFV;
static BDSDiagCounter g_diagAdvertising;
static BDSDiagCounter g_diagProcess;
static BDSDiagCounter g_diagLocaleCarrier;
static BDSDiagCounter g_diagScreenStorage;
static BDSDiagCounter g_diagBaiduSDK;
static BDSDiagCounter g_diagSysctl;
static BDSDiagCounter g_diagKeychain;
static BDSDiagCounter g_diagUserAgent;
static BDSDiagCounter g_diagDyld;
static BDSDiagCounter g_diagCFiles;
static BDSDiagCounter g_diagObjCJailbreak;
static BDSDiagCounter g_diagBundles;
static BDSDiagCounter g_diagWiFi;
static BDSDiagCounter g_diagLocalIP;
static BDSDiagCounter g_diagAppGroup;
static BDSDiagCounter g_diagPasteboard;
static BDSDiagCounter g_diagBootTime;
static BDSDiagCounter g_diagCPU;
static BDSDiagCounter g_diagLocation;
static BDSDiagCounter g_diagProxy;
static BDSDiagCounter g_diagStatfs;
static BDSDiagCounter g_diagDlopen;
static BDSDiagCounter g_diagUbiquity;
static BDSDiagCounter g_diagPrivacy;
static BDSDiagCounter g_diagWebKitCookie;
static BDSDiagCounter g_diagBattery;
static BDSDiagCounter g_diagBaiduTargeted;
static BDSDiagCounter g_diagBlockLaunchTime;
static BDSDiagCounter g_diagInstallList;
static BDSDiagCounter g_diagProbe;
// 0–25 跟已装名单顺序一致，26 微信，27 支付宝。
static uint64_t g_schemeAsk[28];

#define BDS_DIAG_RECORD(counter, state) do { \
    __atomic_fetch_add(&(counter).hits, 1, __ATOMIC_RELAXED); \
    if ((state) == BDSDiagStatePassed) { \
        __atomic_fetch_add(&(counter).passed, 1, __ATOMIC_RELAXED); \
    } else if ((state) == BDSDiagStateBlocked) { \
        __atomic_fetch_add(&(counter).blocked, 1, __ATOMIC_RELAXED); \
    } else { \
        __atomic_fetch_add(&(counter).changed, 1, __ATOMIC_RELAXED); \
    } \
    __atomic_store_n(&(counter).lastState, (int)(state), __ATOMIC_RELAXED); \
} while (0)

static uint64_t bds_diag_load64(volatile uint64_t *value) {
    return __atomic_load_n(value, __ATOMIC_RELAXED);
}

static int bds_diag_load_state(volatile int *value) {
    return __atomic_load_n(value, __ATOMIC_RELAXED);
}

static void bds_diag_reset_counter(BDSDiagCounter *counter) {
    __atomic_store_n(&counter->hits, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&counter->passed, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&counter->changed, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&counter->blocked, 0, __ATOMIC_RELAXED);
    __atomic_store_n(&counter->lastState, BDSDiagStateNever, __ATOMIC_RELAXED);
}

static void BDSSwipeResetLog(void);

static void bds_diag_reset_all(void) {
    BDSDiagCounter *counters[] = {
        &g_diagUIDevice, &g_diagIDFV, &g_diagAdvertising, &g_diagProcess,
        &g_diagLocaleCarrier, &g_diagScreenStorage, &g_diagBaiduSDK,
        &g_diagSysctl, &g_diagKeychain, &g_diagUserAgent, &g_diagDyld,
        &g_diagCFiles, &g_diagObjCJailbreak, &g_diagBundles,
        &g_diagWiFi, &g_diagLocalIP, &g_diagAppGroup, &g_diagPasteboard,
        &g_diagBootTime, &g_diagCPU, &g_diagLocation, &g_diagProxy,
        &g_diagStatfs, &g_diagDlopen, &g_diagUbiquity, &g_diagPrivacy,
        &g_diagWebKitCookie,
        &g_diagBattery, &g_diagBaiduTargeted, &g_diagBlockLaunchTime,
        &g_diagInstallList, &g_diagProbe
    };
    for (size_t i = 0; i < sizeof(counters) / sizeof(counters[0]); i++) {
        bds_diag_reset_counter(counters[i]);
    }
    for (int i = 0; i < 28; i++) __atomic_store_n(&g_schemeAsk[i], 0, __ATOMIC_RELAXED);
    BDSSwipeResetLog();
}

#pragma mark - 【零、基础框架】ObjC Runtime Hook 工具

static void hookInst(Class cls, SEL sel, IMP newImp, IMP *oldImp) {
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) {
        if (oldImp) *oldImp = method_getImplementation(m);
        method_setImplementation(m, newImp);
    }
}

static void hookClass(Class cls, SEL sel, IMP newImp, IMP *oldImp) {
    if (!cls) return;
    Method m = class_getClassMethod(cls, sel);
    if (m) {
        if (oldImp) *oldImp = method_getImplementation(m);
        method_setImplementation(m, newImp);
    }
}

#pragma mark - 【五、神级】拦截启动时间上报（百度极速 BBALaunchDeviceInfoDBHelper）
// 7.17.0 已从二进制确认签名：
//   selectRecentLaunchTimeLimit:  types=@24@0:8q16  → 返回 NSArray，参数 long long
//   selectAllLaunchTime            types=@16@0:8     → 返回 NSArray，无参
// 上报模块（设备粘性 / certscore）发"历史启动时间"前，先调这两个从 device_info.db 捞记录。
// 开关开时返回空数组，它就没有真实启动时间可发；本地 db 照写、App 正常用。
// 每次都读开关：运行期关掉立即放行，不重启也能停。
static NSArray *(*g_bdsOrigSelRecent)(id, SEL, long long) = NULL;
static NSArray *BDSNewSelRecent(id self, SEL _cmd, long long limit) {
    if (cfgBool(@"blockLaunchTimeUpload", YES)) {
        BDS_DIAG_RECORD(g_diagBlockLaunchTime, BDSDiagStateBlocked);
        return @[];
    }
    return g_bdsOrigSelRecent ? g_bdsOrigSelRecent(self, _cmd, limit) : @[];
}
static NSArray *(*g_bdsOrigSelAll)(id, SEL) = NULL;
static NSArray *BDSNewSelAll(id self, SEL _cmd) {
    if (cfgBool(@"blockLaunchTimeUpload", YES)) {
        BDS_DIAG_RECORD(g_diagBlockLaunchTime, BDSDiagStateBlocked);
        return @[];
    }
    return g_bdsOrigSelAll ? g_bdsOrigSelAll(self, _cmd) : @[];
}
static void BDSInstallLaunchTimeBlocking(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = NSClassFromString(@"BBALaunchDeviceInfoDBHelper");
        if (!cls) return;  // 类不存在（别的 App / 旧版本）直接不装，不崩
        hookInst(cls, @selector(selectRecentLaunchTimeLimit:), (IMP)BDSNewSelRecent, (IMP *)&g_bdsOrigSelRecent);
        hookInst(cls, @selector(selectAllLaunchTime), (IMP)BDSNewSelAll, (IMP *)&g_bdsOrigSelAll);
    });
}

#pragma mark - 【零、基础框架】fishhook（内嵌，GOT 符号重绑定）
// fishhook 通过修改各 image 的 __la_symbol_ptr / __nl_symbol_ptr 中的指针来 hook C 函数。
// 原始地址保存在 rebinding.replaced 中，直接指向 libSystem 真实实现，
// 调用原始函数不经过 GOT，因此结构上不可能出现 DYLD_INTERPOSE + dlsym 的递归问题。

// 架构类型定义（标准 fishhook 的 __LP64__ 类型块）
#ifdef __LP64__
typedef struct mach_header_64 bds_mach_header_t;
typedef struct segment_command_64 bds_segment_command_t;
typedef struct section_64 bds_section_t;
typedef struct nlist_64 bds_nlist_t;
#define BDS_LC_SEGMENT LC_SEGMENT_64
#else
typedef struct mach_header bds_mach_header_t;
typedef struct segment_command bds_segment_command_t;
typedef struct section bds_section_t;
typedef struct nlist bds_nlist_t;
#define BDS_LC_SEGMENT LC_SEGMENT
#endif

// SEG_DATA_CONST 在旧版 SDK 中未定义（官方 fishhook 同样做此兼容）
#ifndef SEG_DATA_CONST
#define SEG_DATA_CONST "__DATA_CONST"
#endif

struct bds_rebinding {
    const char *name;
    void *replacement;
    void **replaced;
};

struct bds_rebindings_entry {
    struct bds_rebinding *rebindings;
    size_t rebindings_nel;
    struct bds_rebindings_entry *next;
};

static struct bds_rebindings_entry *bds_rebindings_head = NULL;

// fishhook 写入时的诊断：vm_protect 失败与 chained fixups 都会让 C 层 hook 静默失效。
static int g_bdsRebindFailures = 0;
static kern_return_t g_bdsLastRebindFailure = KERN_SUCCESS;

static vm_address_t bds_page_mask(void) {
    vm_size_t page = vm_page_size;
    if (page == 0) {
        long sysPage = sysconf(_SC_PAGESIZE);
        page = sysPage > 0 ? (vm_size_t)sysPage : 16384;
    }
    return (vm_address_t)(page - 1);
}

static int bds_prepend_rebindings(struct bds_rebindings_entry **head,
                                  struct bds_rebinding rebindings[],
                                  size_t nel) {
    struct bds_rebindings_entry *new_entry =
        (struct bds_rebindings_entry *)malloc(sizeof(struct bds_rebindings_entry));
    if (!new_entry) return -1;
    new_entry->rebindings =
        (struct bds_rebinding *)malloc(sizeof(struct bds_rebinding) * nel);
    if (!new_entry->rebindings) { free(new_entry); return -1; }
    memcpy(new_entry->rebindings, rebindings, sizeof(struct bds_rebinding) * nel);
    new_entry->rebindings_nel = nel;
    new_entry->next = *head;
    *head = new_entry;
    return 0;
}

static void bds_perform_rebinding_with_section(struct bds_rebindings_entry *rebindings,
                                               bds_section_t *section,
                                               intptr_t slide,
                                               bds_nlist_t *symtab,
                                               uint32_t nsyms,
                                               char *strtab,
                                               uint32_t *indirect_symtab,
                                               uint32_t nindirectsyms) {
    uint32_t *indirect_symbol_indices = indirect_symtab + section->reserved1;
    void **indirect_symbol_bindings = (void **)((uintptr_t)slide + section->addr);
    uint32_t pointer_count = (uint32_t)(section->size / sizeof(void *));

    // 越界保护：reserved1 + 指针数不能超过间接符号表大小
    if (section->reserved1 >= nindirectsyms ||
        pointer_count > nindirectsyms - section->reserved1) {
        return;
    }

    int protected_region = 0;  // 延迟 vm_protect：找到匹配符号后才解除写保护

    for (uint i = 0; i < pointer_count; i++) {
        uint32_t symtab_index = indirect_symbol_indices[i];
        if (symtab_index == INDIRECT_SYMBOL_ABS || symtab_index == INDIRECT_SYMBOL_LOCAL ||
            symtab_index == (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS)) {
            continue;
        }
        if (symtab_index >= nsyms) continue;  // 符号表越界，跳过
        uint32_t strtab_offset = symtab[symtab_index].n_un.n_strx;
        char *symbol_name = strtab + strtab_offset;
        if (!symbol_name[0] || !symbol_name[1]) continue;
        struct bds_rebindings_entry *cur = rebindings;
        while (cur) {
            for (uint j = 0; j < cur->rebindings_nel; j++) {
                if (strcmp(&symbol_name[1], cur->rebindings[j].name) == 0) {
                    // 延迟到真正需要写入时才解除该 GOT 区域的写保护
                    // 地址与长度按页对齐，否则 vm_protect 可能整体失败。
                    if (!protected_region) {
                        vm_address_t page_mask = bds_page_mask();
                        vm_address_t page_start = (vm_address_t)indirect_symbol_bindings & ~page_mask;
                        vm_address_t page_end = ((vm_address_t)indirect_symbol_bindings
                            + (vm_size_t)section->size + page_mask) & ~page_mask;
                        kern_return_t vr = vm_protect(mach_task_self(), page_start,
                            (vm_size_t)(page_end - page_start), NO,
                            VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                        if (vr != KERN_SUCCESS) {
                            g_bdsRebindFailures++;
                            g_bdsLastRebindFailure = vr;
                            return;
                        }
                        protected_region = 1;
                    }
                    // 记录原函数地址：与官方 fishhook 一致，不挑节类型
                    // （惰性槽位里的值同样可用）。只加两条保险：
                    // 槽位里不能已经是替换目标，且已经记到过就不再覆写。
                    // 注意：这里不能加 “只从 S_NON_LAZY 槽位取” 的限制，
                    // 否则惰性槽位永远记不到原函数，orig_* 保持 NULL，
                    // 替换函数会一律返回失败（stat/access 报错、dlopen 返回 NULL），
                    // 表现为 App 一启动就闪退。
                    if (cur->rebindings[j].replaced != NULL &&
                        *(cur->rebindings[j].replaced) == NULL &&
                        indirect_symbol_bindings[i] != cur->rebindings[j].replacement) {
                        *(cur->rebindings[j].replaced) = indirect_symbol_bindings[i];
                    }
                    indirect_symbol_bindings[i] = cur->rebindings[j].replacement;
                    goto bds_symbol_loop;
                }
            }
            cur = cur->next;
        }
    bds_symbol_loop:;
    }
}

static void bds_rebind_symbols_for_image(struct bds_rebindings_entry *rebindings,
                                         const struct mach_header *header,
                                         intptr_t slide) {
    if (header->magic != MH_MAGIC_64 && header->magic != MH_MAGIC) return;

    bds_segment_command_t *cur_seg_cmd;
    bds_segment_command_t *linkedit_segment = NULL;
    struct symtab_command *symtab_cmd = NULL;
    struct dysymtab_command *dysymtab_cmd = NULL;

    uintptr_t cur = (uintptr_t)header + sizeof(bds_mach_header_t);
    for (uint i = 0; i < header->ncmds; i++, cur += cur_seg_cmd->cmdsize) {
        cur_seg_cmd = (bds_segment_command_t *)cur;
        if (cur_seg_cmd->cmd == BDS_LC_SEGMENT) {
            if (strcmp(cur_seg_cmd->segname, SEG_LINKEDIT) == 0) {
                linkedit_segment = cur_seg_cmd;
            }
        } else if (cur_seg_cmd->cmd == LC_SYMTAB) {
            symtab_cmd = (struct symtab_command *)cur_seg_cmd;
        } else if (cur_seg_cmd->cmd == LC_DYSYMTAB) {
            dysymtab_cmd = (struct dysymtab_command *)cur_seg_cmd;
        }
    }

    if (!symtab_cmd || !dysymtab_cmd || !linkedit_segment) return;
    // chained fixups 镜像的间接符号表为空：以前静默跳过，现在记一笔。
    if (dysymtab_cmd->nindirectsyms == 0) { g_bdsRebindFailures++; return; }

    uintptr_t linkedit_base =
        (uintptr_t)slide + linkedit_segment->vmaddr - linkedit_segment->fileoff;
    bds_nlist_t *symtab = (bds_nlist_t *)(linkedit_base + symtab_cmd->symoff);
    char *strtab = (char *)(linkedit_base + symtab_cmd->stroff);
    uint32_t *indirect_symtab =
        (uint32_t *)(linkedit_base + dysymtab_cmd->indirectsymoff);

    cur = (uintptr_t)header + sizeof(bds_mach_header_t);
    for (uint i = 0; i < header->ncmds; i++, cur += cur_seg_cmd->cmdsize) {
        cur_seg_cmd = (bds_segment_command_t *)cur;
        if (cur_seg_cmd->cmd == BDS_LC_SEGMENT) {
            // 只扫描 __DATA 和 __DATA_CONST（官方 fishhook 同样如此）。
            // 不扫描 __AUTH/__AUTH_CONST：arm64e 上这些段的 GOT 指针带 PAC 签名，
            // 直接写入未签名指针会在调用时触发认证失败崩溃。
            if (strcmp(cur_seg_cmd->segname, SEG_DATA) != 0 &&
                strcmp(cur_seg_cmd->segname, SEG_DATA_CONST) != 0) {
                continue;
            }
            for (uint j = 0; j < cur_seg_cmd->nsects; j++) {
                bds_section_t *sect =
                    (bds_section_t *)(cur + sizeof(bds_segment_command_t)) + j;
                uint8_t sect_type = sect->flags & SECTION_TYPE;
                if (sect_type == S_LAZY_SYMBOL_POINTERS ||
                    sect_type == S_NON_LAZY_SYMBOL_POINTERS) {
                    bds_perform_rebinding_with_section(rebindings, sect, slide,
                                                       symtab, symtab_cmd->nsyms,
                                                       strtab, indirect_symtab,
                                                       dysymtab_cmd->nindirectsyms);
                }
            }
        }
    }
}

static void bds_rebind_symbols_for_image_cb(const struct mach_header *mh, intptr_t slide) {
    bds_rebind_symbols_for_image(bds_rebindings_head, mh, slide);
}

static int bds_rebind_symbols(struct bds_rebinding rebindings[], size_t nel) {
    int retval = bds_prepend_rebindings(&bds_rebindings_head, rebindings, nel);
    if (retval < 0) return retval;
    if (bds_rebindings_head->next == NULL) {
        // 第一次调用：注册 dyld 回调，回调会立即对所有已加载 image 执行 rebind
        _dyld_register_func_for_add_image(bds_rebind_symbols_for_image_cb);
    } else {
        // 后续调用：手动对已加载 image 执行 rebind
        uint32_t c = _dyld_image_count();
        for (uint32_t i = 0; i < c; i++) {
            bds_rebind_symbols_for_image(bds_rebindings_head,
                                         _dyld_get_image_header(i),
                                         _dyld_get_image_vmaddr_slide(i));
        }
    }
    return retval;
}

#pragma mark - 【六、禁区】统一越狱路径表（C 数组，默认不启用）

static const char *bds_jailbreak_path_strings[] = {
    "/Applications/Cydia.app",
    "/Applications/Sileo.app",
    "/Applications/Zebra.app",
    "/Applications/Installer.app",
    "/Library/MobileSubstrate",
    "/Library/MobileSubstrate/DynamicLibraries",
    "/usr/sbin/sshd",
    "/usr/libexec/sftp-server",
    "/usr/libexec/ssh-keysign",
    "/etc/apt",
    "/etc/ssh/sshd_config",
    "/private/var/lib/apt",
    "/private/var/lib/cydia",
    "/private/var/stash",
    "/private/var/tmp/cydia.log",
    "/usr/bin/sshd",
    "/usr/bin/cycript",
    "/usr/lib/libsubstrate.dylib",
    "/usr/lib/libhooker.dylib",
    "/usr/lib/libellekit.dylib",
    "/usr/lib/TweakInject",
    "/bin/bash",
    "/bin/sh",
    "/usr/bin/ssh",
    "/var/jb",
    "/var/jb/Library",
    "/var/jb/basebin",
    "/private/var/jb",
    "/private/preboot",
    "/var/jb/usr/lib/TweakInject",
    "/.bootstrapped_electra",
    "/.cydia_no_stash",
    "/.installed_unc0ver",
    "/jb",
    "/var/LIY",
    "/var/Memory.me",
    "/var/checkra1n.dmg",
    NULL
};

static int bds_c_is_jailbreak_path(const char *path) {
    if (!path) return 0;
    for (int i = 0; bds_jailbreak_path_strings[i]; i++) {
        const char *p = bds_jailbreak_path_strings[i];
        size_t len = strlen(p);
        if (strcmp(path, p) == 0) return 1;
        if (strncmp(path, p, len) == 0 && path[len] == '/') return 1;
    }
    return 0;
}

#pragma mark - 【一、基础】UIDevice 机型与系统版本 Hook

static IMP orig_systemVersion = NULL;
static NSString *new_systemVersion(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStatePassed);
        return orig_systemVersion ? ((NSString *(*)(id, SEL))orig_systemVersion)(self, _cmd) : @"";
    }
    BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStateChanged);
    return cfgStr(@"systemVersion", @"15.4.1");
}

static IMP orig_model = NULL;
static NSString *new_model(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStatePassed);
        return orig_model ? ((NSString *(*)(id, SEL))orig_model)(self, _cmd) : @"iPhone";
    }
    BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStateChanged);
    return cfgStr(@"deviceModel", @"iPhone");
}

static IMP orig_localizedModel = NULL;
static NSString *new_localizedModel(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStatePassed);
        return orig_localizedModel ? ((NSString *(*)(id, SEL))orig_localizedModel)(self, _cmd) : @"iPhone";
    }
    BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStateChanged);
    return cfgStr(@"marketingModel", @"iPhone");
}

static IMP orig_name = NULL;
static NSString *new_name(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStatePassed);
        return orig_name ? ((NSString *(*)(id, SEL))orig_name)(self, _cmd) : @"iPhone";
    }
    BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStateChanged);
    return cfgStr(@"deviceName", @"iPhone");
}

static IMP orig_systemName = NULL;
static NSString *new_systemName(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStatePassed);
        return orig_systemName ? ((NSString *(*)(id, SEL))orig_systemName)(self, _cmd) : @"iOS";
    }
    BDS_DIAG_RECORD(g_diagUIDevice, BDSDiagStateChanged);
    return @"iOS";
}

#pragma mark - 【二、中级】电池电量与未充电状态伪装
//
// 状态固定未充电。每天第一次打开在 40%~90% 抽一次，当天第 2/3/4 次接着往下掉。
// 当天最低停在 25%。开着每掉 1% 用 10~20 分钟，关掉或挂起每掉 1% 用 40~90 分钟。
// 两档速度由总一键 / 一键基础定下来，下一天第一次打开只换电量，不换速度。
// 电量用万分比记在配置里，同一天重开接着往下走。
static float g_fakeBatteryBasePct = -1.0f;
static float g_batteryFloorPct = 0.25f;
static double g_batterySecondsPerPct = 900.0;
static double g_batteryIdleSecondsPerPct = 3600.0;
static float g_batteryLevel = -1.0f;
static CFAbsoluteTime g_batteryLastTick = 0;
static long long g_batteryLoadedBaseTime = 0;
static BOOL g_batteryReady = NO;
static BOOL g_batteryForeground = NO;
static NSInteger g_batteryShownPct = -1;
static NSString *g_batteryDayKey = nil;

static id bds_battery_sync(void) {
    static id token;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ token = [NSObject new]; });
    return token;
}

static NSString *bds_battery_today_key(void) {
    NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
    fmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    fmt.timeZone = [NSTimeZone localTimeZone];
    fmt.dateFormat = @"yyyy-MM-dd";
    return [fmt stringFromDate:[NSDate date]] ?: @"";
}

static NSInteger bds_battery_random_day_pct(void) {
    return 40 + (NSInteger)arc4random_uniform(51); // 40~90
}

static NSInteger bds_battery_random_active_seconds(void) {
    return 600 + (NSInteger)arc4random_uniform(601); // 10~20 分钟
}

static NSInteger bds_battery_random_idle_seconds(void) {
    return 2400 + (NSInteger)arc4random_uniform(3001); // 40~90 分钟
}

static void bds_battery_clamp(void) {
    if (g_batteryLevel < g_batteryFloorPct) g_batteryLevel = g_batteryFloorPct;
    if (g_fakeBatteryBasePct > 0.0f && g_batteryLevel > g_fakeBatteryBasePct) {
        g_batteryLevel = g_fakeBatteryBasePct;
    }
}

// 进程没在跑的那段，以及挂起超过 3 分钟的那段，都按待机速度扣。
static void bds_battery_apply(BOOL active) {
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    double gap = now - g_batteryLastTick;
    if (gap < 0) gap = 0;
    BOOL useActive = active && gap > 0 && gap <= 180.0;
    double sp = useActive ? g_batterySecondsPerPct : g_batteryIdleSecondsPerPct;
    if (sp < 1) sp = useActive ? 900.0 : 3600.0;
    if (gap > 0) {
        g_batteryLevel -= (float)(gap / sp / 100.0);
        bds_battery_clamp();
    }
    g_batteryLastTick = now;
}

static void bds_battery_persist(BOOL force) {
    long long cfgBase = (long long)cfgInt(@"batteryBaseTime", 0);
    if (cfgBase > g_batteryLoadedBaseTime) return;
    NSInteger milli = (NSInteger)lroundf(g_batteryLevel * 10000.0f);
    if (milli < 0) milli = 0;
    if (milli > 10000) milli = 10000;
    NSInteger shown = (NSInteger)lroundf(g_batteryLevel * 100.0f);
    long long now = (long long)NSDate.date.timeIntervalSince1970;
    BOOL pctChanged = shown != g_batteryShownPct;
    if (!force && !pctChanged) return;
    g_batteryShownPct = shown;
    NSString *day = g_batteryDayKey.length ? g_batteryDayKey : bds_battery_today_key();
    saveConfigValues(@{
        @"batteryBasePct": @((NSInteger)lroundf(g_fakeBatteryBasePct * 100.0f)),
        @"batteryFloorPct": @25,
        @"batterySecondsPerPct": @((NSInteger)lround(g_batterySecondsPerPct)),
        @"batteryIdleSecondsPerPct": @((NSInteger)lround(g_batteryIdleSecondsPerPct)),
        @"batteryBaseTime": @(g_batteryLoadedBaseTime),
        @"batteryLastMilli": @(milli),
        @"batteryLastTime": @(now),
        @"batteryDayKey": day ?: @"",
    });
}

static void bds_battery_load_speeds(void) {
    NSInteger active = cfgInt(@"batterySecondsPerPct", 0);
    if (active < 600 || active > 1200) active = bds_battery_random_active_seconds();
    g_batterySecondsPerPct = (double)active;
    NSInteger idle = cfgInt(@"batteryIdleSecondsPerPct", 0);
    if (idle < 2400 || idle > 5400) idle = bds_battery_random_idle_seconds();
    g_batteryIdleSecondsPerPct = (double)idle;
    g_batteryFloorPct = 0.25f;
}

static void bds_battery_start_new_day(NSInteger basePct, BOOL redrawSpeeds) {
    if (basePct < 40 || basePct > 90) basePct = bds_battery_random_day_pct();
    long long now = (long long)NSDate.date.timeIntervalSince1970;
    g_fakeBatteryBasePct = (float)basePct / 100.0f;
    g_batteryFloorPct = 0.25f;
    if (redrawSpeeds) {
        g_batterySecondsPerPct = (double)bds_battery_random_active_seconds();
        g_batteryIdleSecondsPerPct = (double)bds_battery_random_idle_seconds();
    } else {
        bds_battery_load_speeds();
    }
    g_batteryLevel = g_fakeBatteryBasePct;
    g_batteryLastTick = CFAbsoluteTimeGetCurrent();
    g_batteryLoadedBaseTime = now;
    g_batteryDayKey = bds_battery_today_key();
    g_batteryReady = YES;
    bds_battery_persist(YES);
}

static void bds_battery_ensure(void) {
    NSString *today = bds_battery_today_key();
    NSString *savedDay = cfgStr(@"batteryDayKey", @"");
    long long baseTime = (long long)cfgInt(@"batteryBaseTime", 0);
    if (g_batteryReady &&
        baseTime == g_batteryLoadedBaseTime &&
        baseTime > 0 &&
        g_batteryDayKey.length &&
        [g_batteryDayKey isEqualToString:today]) {
        return;
    }

    bds_battery_load_speeds();
    NSInteger base = cfgInt(@"batteryBasePct", 0);
    BOOL newDay = !savedDay.length || ![savedDay isEqualToString:today] || base <= 0;
    if (newDay) {
        // 换天或还没抽过：只换当天起始电量。速度已有就沿用，没有才现抽。
        BOOL needSpeeds = (cfgInt(@"batterySecondsPerPct", 0) < 600 ||
                           cfgInt(@"batterySecondsPerPct", 0) > 1200 ||
                           cfgInt(@"batteryIdleSecondsPerPct", 0) < 2400 ||
                           cfgInt(@"batteryIdleSecondsPerPct", 0) > 5400);
        bds_battery_start_new_day(bds_battery_random_day_pct(), needSpeeds);
        return;
    }

    g_fakeBatteryBasePct = (float)base / 100.0f;
    g_batteryFloorPct = 0.25f;
    g_batteryDayKey = savedDay;
    NSInteger milli = cfgInt(@"batteryLastMilli", 0);
    long long lastUnix = (long long)cfgInt(@"batteryLastTime", 0);
    if (milli > 0 && lastUnix > 0) {
        g_batteryLevel = (float)milli / 10000.0f;
        g_batteryLastTick = (CFAbsoluteTime)lastUnix - kCFAbsoluteTimeIntervalSince1970;
    } else {
        g_batteryLevel = g_fakeBatteryBasePct;
        g_batteryLastTick = CFAbsoluteTimeGetCurrent();
    }
    bds_battery_clamp();
    bds_battery_apply(NO);
    g_batteryLoadedBaseTime = baseTime > 0 ? baseTime : (long long)NSDate.date.timeIntervalSince1970;
    g_batteryReady = YES;
    bds_battery_persist(YES);
}

static void bds_battery_schedule(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(60 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (!cfgBool(@"spoofBattery", NO)) return;
        @synchronized (bds_battery_sync()) {
            bds_battery_ensure();
            if (g_batteryForeground) {
                bds_battery_apply(YES);
                bds_battery_persist(YES);
            }
        }
        bds_battery_schedule();
    });
}

static void bds_battery_start(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
            [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil
                             queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                (void)note;
                @synchronized (bds_battery_sync()) {
                    if (!g_batteryReady || !g_batteryForeground) return;
                    bds_battery_apply(YES);
                    g_batteryForeground = NO;
                    bds_battery_persist(YES);
                }
            }];
            [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
                             queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                (void)note;
                @synchronized (bds_battery_sync()) {
                    bds_battery_ensure();
                    if (!g_batteryForeground) bds_battery_apply(NO);
                    g_batteryForeground = YES;
                    bds_battery_persist(YES);
                }
            }];
            @synchronized (bds_battery_sync()) {
                bds_battery_ensure();
                if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
                    g_batteryForeground = YES;
                }
            }
            bds_battery_schedule();
        });
    });
}

static float bds_battery_level(void) {
    @synchronized (bds_battery_sync()) {
        bds_battery_ensure();
        bds_battery_apply(g_batteryForeground);
        bds_battery_persist(NO);
        return g_batteryLevel;
    }
}
static IMP orig_batteryLevel = NULL;
static float new_batteryLevel(id self, SEL _cmd) {
    if (!cfgBool(@"spoofBattery", NO)) {
        typedef float (*BatteryLevelIMP)(id, SEL);
        if (orig_batteryLevel) return ((BatteryLevelIMP)orig_batteryLevel)(self, _cmd);
        return -1.0f;
    }
    BDS_DIAG_RECORD(g_diagBattery, BDSDiagStateChanged);
    return bds_battery_level();
}

static IMP orig_batteryState = NULL;
static NSInteger new_batteryState(id self, SEL _cmd) {
    if (!cfgBool(@"spoofBattery", NO)) {
        typedef NSInteger (*BatteryStateIMP)(id, SEL);
        if (orig_batteryState) return ((BatteryStateIMP)orig_batteryState)(self, _cmd);
        return 0;
    }
    BDS_DIAG_RECORD(g_diagBattery, BDSDiagStateChanged);
    return 1; // UIDeviceBatteryStateUnplugged：用户明确要求固定“未充电”
}

// batteryMonitoringEnabled 是读 batteryLevel 的前置属性。
// 不一起给“已启用”的话，有些代码会先判断它、未启用就直接跳过读取。
static IMP orig_batteryMonitoringEnabled = NULL;
static BOOL new_batteryMonitoringEnabled(id self, SEL _cmd) {
    if (!cfgBool(@"spoofBattery", NO)) {
        if (orig_batteryMonitoringEnabled) {
            return ((BOOL (*)(id, SEL))orig_batteryMonitoringEnabled)(self, _cmd);
        }
        return NO;
    }
    BDS_DIAG_RECORD(g_diagBattery, BDSDiagStateChanged);
    return YES;
}

static IMP orig_identifierForVendor = NULL;
static NSUUID *new_identifierForVendor(id self, SEL _cmd) {
    if (!cfgBool(@"spoofBaiduSDK", NO) || !BDSRandomModeWasRun(g_config, @"advanced")) {
        BDS_DIAG_RECORD(g_diagIDFV, BDSDiagStatePassed);
        if (orig_identifierForVendor) {
            return ((NSUUID *(*)(id, SEL))orig_identifierForVendor)(self, _cmd);
        }
        return nil;
    }
    NSString *uuid = cfgStr(@"idfv", @"");
    NSUUID *value = [[NSUUID alloc] initWithUUIDString:uuid];
    if (value) {
        BDS_DIAG_RECORD(g_diagIDFV, BDSDiagStateChanged);
        return value;
    }
    BDS_DIAG_RECORD(g_diagIDFV, BDSDiagStatePassed);
    if (orig_identifierForVendor) {
        return ((NSUUID *(*)(id, SEL))orig_identifierForVendor)(self, _cmd);
    }
    return nil;
}

#pragma mark - 【四、王级】ASIdentifierManager（广告标识 IDFA / ATT）Hook

static IMP orig_advertisingIdentifier = NULL;

static NSInteger bds_realTrackingAuthorizationStatus(void) {
    Class cls = objc_getClass("ATTrackingManager");
    SEL sel = NSSelectorFromString(@"trackingAuthorizationStatus");
    Method method = cls ? class_getClassMethod(cls, sel) : NULL;
    if (!method) return -1;
    IMP imp = method_getImplementation(method);
    return imp ? ((NSInteger (*)(id, SEL))imp)(cls, sel) : -1;
}

static BOOL bds_realAdvertisingTrackingEnabled(id manager) {
    NSInteger status = bds_realTrackingAuthorizationStatus();
    if (status >= 0) return status == 3; // ATTrackingManagerAuthorizationStatusAuthorized
    SEL sel = @selector(isAdvertisingTrackingEnabled);
    Method method = class_getInstanceMethod([manager class], sel);
    IMP imp = method ? method_getImplementation(method) : NULL;
    return imp ? ((BOOL (*)(id, SEL))imp)(manager, sel) : NO;
}

static NSUUID *new_advertisingIdentifier(id self, SEL _cmd) {
    NSUUID *original = orig_advertisingIdentifier
        ? ((NSUUID *(*)(id, SEL))orig_advertisingIdentifier)(self, _cmd) : nil;
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofAdvertisingIdentifiers", NO) ||
        !BDSRandomModeWasRun(g_config, @"advanced")) {
        BDS_DIAG_RECORD(g_diagAdvertising, BDSDiagStatePassed);
        return original;
    }
    NSUUID *value = nil;
    if (bds_realAdvertisingTrackingEnabled(self)) {
        NSString *uuid = cfgStr(@"idfa", @"FEDCBA98-7654-3210-FEDC-BA9876543210");
        value = [[NSUUID alloc] initWithUUIDString:uuid] ?: original;
    } else {
        value = [[NSUUID alloc] initWithUUIDString:@"00000000-0000-0000-0000-000000000000"];
    }
    BOOL changed = original ? ![value isEqual:original] : value != nil;
    BDS_DIAG_RECORD(g_diagAdvertising, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    return value;
}

// ATT 和“广告跟踪已开启”保持系统真实状态，不再 hook。

#pragma mark - 【一、基础】NSProcessInfo 主机名与内存参数 Hook

static IMP orig_operatingSystemVersionString = NULL;
static NSString *new_operatingSystemVersionString(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagProcess, BDSDiagStatePassed);
        return orig_operatingSystemVersionString
            ? ((NSString *(*)(id, SEL))orig_operatingSystemVersionString)(self, _cmd) : @"";
    }
    BDS_DIAG_RECORD(g_diagProcess, BDSDiagStateChanged);
    NSString *v = cfgStr(@"systemVersion", @"15.4.1");
    NSString *b = cfgStr(@"systemBuild", @"19E258");
    return [NSString stringWithFormat:@"Version %@ (Build %@)", v, b];
}

static IMP orig_operatingSystemVersion = NULL;
static NSOperatingSystemVersion new_operatingSystemVersion(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO)) {
        BDS_DIAG_RECORD(g_diagProcess, BDSDiagStatePassed);
        if (orig_operatingSystemVersion) {
            return ((NSOperatingSystemVersion (*)(id, SEL))orig_operatingSystemVersion)(self, _cmd);
        }
        NSOperatingSystemVersion fallback = {15, 7, 1};
        return fallback;
    }
    BDS_DIAG_RECORD(g_diagProcess, BDSDiagStateChanged);
    NSOperatingSystemVersion v = {15, 7, 1};
    NSString *s = cfgStr(@"systemVersion", @"15.4.1");
    NSArray *p = [s componentsSeparatedByString:@"."];
    if (p.count >= 1) v.majorVersion = [p[0] integerValue];
    if (p.count >= 2) v.minorVersion = [p[1] integerValue];
    if (p.count >= 3) v.patchVersion = [p[2] integerValue];
    return v;
}

static IMP orig_hostName = NULL;
static NSString *new_hostName(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofProcessHardware", NO)) {
        BDS_DIAG_RECORD(g_diagProcess, BDSDiagStatePassed);
        return orig_hostName ? ((NSString *(*)(id, SEL))orig_hostName)(self, _cmd) : @"iPhone";
    }
    BDS_DIAG_RECORD(g_diagProcess, BDSDiagStateChanged);
    return cfgStr(@"kernHostname", @"iPhone");
}

static IMP orig_physicalMemory = NULL;
static unsigned long long new_physicalMemory(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofProcessHardware", NO)) {
        BDS_DIAG_RECORD(g_diagProcess, BDSDiagStatePassed);
        return orig_physicalMemory
            ? ((unsigned long long (*)(id, SEL))orig_physicalMemory)(self, _cmd)
            : (4096ULL * 1024 * 1024);
    }
    BDS_DIAG_RECORD(g_diagProcess, BDSDiagStateChanged);
    return (unsigned long long)cfgInt(@"memorySize", 4096) * 1024 * 1024;
}

// NSProcessInfo.systemUptime = 设备已运行秒数，与 kern.boottime 是同一事实的两种表示：
//     当前时间 − kern.boottime = systemUptime
// 探针实测：百度在一次会话里读它 31~109 次，是最高频字段之一。
// 原先只钩了 sysctl 那条路（kern.boottime），这条没钩 —— 两条路会给出互相矛盾的
// 运行时长（开机时刻被推早了，秒数却还是真实值）。
//
// 安全约束：钩子函数内只做一次加法，不读配置、不加锁、不分配内存。
// 偏移量在启动时算好存 g_bootOffsetSeconds。
static IMP orig_systemUptime = NULL;
static NSTimeInterval new_systemUptime(id self, SEL _cmd) {
    NSTimeInterval real = orig_systemUptime
        ? ((NSTimeInterval (*)(id, SEL))orig_systemUptime)(self, _cmd) : 0;
    g_lastRealUptime = real;
    if (!BDS_ATOMIC_GET(g_spoofBootTimeC) || g_bootOffsetSeconds <= 0) {
        BDS_DIAG_RECORD(g_diagProcess, BDSDiagStatePassed);
        return real;
    }
    BDS_DIAG_RECORD(g_diagProcess, BDSDiagStateChanged);
    // 目标：与 kern.boottime 那条路一致（真清醒时长 + 偏移）。
    return real + g_uptimeAddOffset;
}

#pragma mark - 【一、基础】NSLocale 语言地区 Hook

static IMP orig_localeIdentifier = NULL;
static NSString *new_localeIdentifier(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofLocale", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        return orig_localeIdentifier ? ((NSString *(*)(id, SEL))orig_localeIdentifier)(self, _cmd) : @"zh_CN";
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    return cfgStr(@"localeIdentifier", @"zh_CN");
}

#pragma mark - 【一、基础】NSTimeZone 时区 Hook（固定 Asia/Shanghai）
//
// 之前完全没有处理时区：地区伪装了，时区还是真机的，两者会矛盾
// （例如自称某国用户，时区却仍是东八区）。
//
// 用户明确要求：时区固定按内地，不做“地区=某国 → 时区=该国时区”的联动。
// 所以这里的做法就是永远返回 Asia/Shanghai（UTC+8）。
//
// 三个常见入口都要盖住：
//   +[NSTimeZone localTimeZone]       最常用
//   +[NSTimeZone systemTimeZone]      次常用
//   +[NSTimeZone defaultTimeZone]     少数代码这样取
// 另外 C 层的 localtime()/gmtime() 不经过 NSTimeZone，但它们读的是系统 TZ 环境，
// 返回的墙钟时间本身就和 Asia/Shanghai 一致（设备在东八区），故无需处理。

// 缓存 Asia/Shanghai，避免每次调用都查时区库；若配置改成其他时区则实时生效
static NSTimeZone *tg_fake_timezone(void) {
    static NSTimeZone *defaultTZ;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        defaultTZ = [NSTimeZone timeZoneWithName:@"Asia/Shanghai"]
                    ?: [NSTimeZone timeZoneForSecondsFromGMT:8 * 3600];
    });
    NSString *name = cfgStr(@"localTimeZone", @"Asia/Shanghai");
    if (!name.length || [name isEqualToString:@"Asia/Shanghai"]) return defaultTZ;
    return [NSTimeZone timeZoneWithName:name] ?: defaultTZ;
}

static IMP orig_localTimeZone = NULL;
static NSTimeZone *new_localTimeZone(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofLocale", NO) || !cfgBool(@"spoofTimeZone", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        if (orig_localTimeZone) return ((NSTimeZone *(*)(id, SEL))orig_localTimeZone)(self, _cmd);
        return [NSTimeZone timeZoneForSecondsFromGMT:8 * 3600];
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    return tg_fake_timezone();
}

static IMP orig_systemTimeZone = NULL;
static NSTimeZone *new_systemTimeZone(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofLocale", NO) || !cfgBool(@"spoofTimeZone", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        if (orig_systemTimeZone) return ((NSTimeZone *(*)(id, SEL))orig_systemTimeZone)(self, _cmd);
        return [NSTimeZone timeZoneForSecondsFromGMT:8 * 3600];
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    return tg_fake_timezone();
}

static IMP orig_defaultTimeZone = NULL;
static NSTimeZone *new_defaultTimeZone(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofLocale", NO) || !cfgBool(@"spoofTimeZone", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        if (orig_defaultTimeZone) return ((NSTimeZone *(*)(id, SEL))orig_defaultTimeZone)(self, _cmd);
        return [NSTimeZone timeZoneForSecondsFromGMT:8 * 3600];
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    return tg_fake_timezone();
}

#pragma mark - 【一、基础】CTTelephonyNetworkInfo / CTCarrier 运营商与蜂窝制式 Hook

// 运营商跟这张卡走。状态栏是联通，接口也报联通，不再另抽移动或电信。
static IMP orig_subscriberCellularProvider = NULL;
static CTCarrier *new_subscriberCellularProvider(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_subscriberCellularProvider) return nil;
    return ((CTCarrier *(*)(id, SEL))orig_subscriberCellularProvider)(self, _cmd);
}

static IMP orig_serviceSubscriberCellularProviders = NULL;
static NSDictionary *new_serviceSubscriberCellularProviders(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_serviceSubscriberCellularProviders) return nil;
    return ((NSDictionary *(*)(id, SEL))orig_serviceSubscriberCellularProviders)(self, _cmd);
}

static IMP orig_carrierName = NULL;
static NSString *new_carrierName(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_carrierName) return nil;
    return ((NSString *(*)(id, SEL))orig_carrierName)(self, _cmd);
}

static IMP orig_mobileCountryCode = NULL;
static NSString *new_mobileCountryCode(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_mobileCountryCode) return nil;
    return ((NSString *(*)(id, SEL))orig_mobileCountryCode)(self, _cmd);
}

static IMP orig_mobileNetworkCode = NULL;
static NSString *new_mobileNetworkCode(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_mobileNetworkCode) return nil;
    return ((NSString *(*)(id, SEL))orig_mobileNetworkCode)(self, _cmd);
}

static IMP orig_isoCountryCode = NULL;
static NSString *new_isoCountryCode(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_isoCountryCode) return nil;
    return ((NSString *(*)(id, SEL))orig_isoCountryCode)(self, _cmd);
}

static IMP orig_allowsVOIP = NULL;
static BOOL new_allowsVOIP(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
    if (!orig_allowsVOIP) return YES;
    return ((BOOL (*)(id, SEL))orig_allowsVOIP)(self, _cmd);
}

// iPhone 12（机型号 iPhone13, 起，含 SE3）才有 5G。更早的机型只报 4G。
// 系统已经返回 4G/5G 时不改。没信号、欠费、停机读到空，才补这一项。
static NSString *bds_filled_radio_tech(void) {
    NSString *machine = cfgStr(@"hwMachine", @"iPhone14,6");
    int major = 0;
    if ([machine hasPrefix:@"iPhone"] && machine.length > 6) {
        major = [[machine substringFromIndex:6] intValue];
    }
    if (major >= 13) return @"CTRadioAccessTechnologyNRNSA";
    return @"CTRadioAccessTechnologyLTE";
}

static NSString *bds_radio_or_fill(NSString *real) {
    if ([real isKindOfClass:[NSString class]] && real.length > 0) return real;
    return bds_filled_radio_tech();
}

static NSString *bds_radio_label(NSString *tech) {
    if (![tech isKindOfClass:[NSString class]] || tech.length == 0) return @"空";
    if ([tech isEqualToString:@"CTRadioAccessTechnologyLTE"]) return @"4G";
    if ([tech hasPrefix:@"CTRadioAccessTechnologyNR"]) return @"5G";
    if ([tech isEqualToString:@"CTRadioAccessTechnologyEdge"] ||
        [tech isEqualToString:@"CTRadioAccessTechnologyGPRS"] ||
        [tech isEqualToString:@"CTRadioAccessTechnologyCDMA1x"]) return @"2G";
    return @"3G";
}

static NSString *bds_radio_from_answers(NSDictionary *services, NSString *single) {
    for (id value in services.objectEnumerator) {
        if ([value isKindOfClass:[NSString class]] && [(NSString *)value length] > 0) return bds_radio_label(value);
    }
    return bds_radio_label(single);
}

static IMP orig_currentRadioAccessTechnology = NULL;
static IMP orig_serviceCurrentRadioAccessTechnology = NULL;

static NSString *bds_radio_seen(BOOL original) {
    CTTelephonyNetworkInfo *info = [CTTelephonyNetworkInfo new];
    NSDictionary *services = nil;
    NSString *single = nil;
    if (original && orig_serviceCurrentRadioAccessTechnology) {
        services = ((NSDictionary *(*)(id, SEL))orig_serviceCurrentRadioAccessTechnology)(info, @selector(serviceCurrentRadioAccessTechnology));
    } else if (!original || !orig_currentRadioAccessTechnology) {
        services = info.serviceCurrentRadioAccessTechnology;
    }
    if (original && orig_currentRadioAccessTechnology) {
        single = ((NSString *(*)(id, SEL))orig_currentRadioAccessTechnology)(info, @selector(currentRadioAccessTechnology));
    } else if (!original || !orig_serviceCurrentRadioAccessTechnology) {
        single = info.currentRadioAccessTechnology;
    }
    return bds_radio_from_answers(services, single);
}

static NSString *new_currentRadioAccessTechnology(id self, SEL _cmd) {
    NSString *real = nil;
    if (orig_currentRadioAccessTechnology) {
        real = ((NSString *(*)(id, SEL))orig_currentRadioAccessTechnology)(self, _cmd);
    }
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofCarrier", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        return real;
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    return bds_radio_or_fill(real);
}

static NSDictionary *new_serviceCurrentRadioAccessTechnology(id self, SEL _cmd) {
    NSDictionary *real = nil;
    if (orig_serviceCurrentRadioAccessTechnology) {
        real = ((NSDictionary *(*)(id, SEL))orig_serviceCurrentRadioAccessTechnology)(self, _cmd);
    }
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofCarrier", NO)) {
        BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStatePassed);
        return real;
    }
    BDS_DIAG_RECORD(g_diagLocaleCarrier, BDSDiagStateChanged);
    for (id value in real.objectEnumerator) {
        if ([value isKindOfClass:[NSString class]] && [(NSString *)value length] > 0) return real;
    }
    return @{@"0000000100000001": bds_filled_radio_tech()};
}

#pragma mark - 【一、基础】UIScreen 屏幕参数 Hook（全局默认关，避免缩放真机界面）

static IMP orig_bounds = NULL;
static CGRect new_bounds(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofScreen", NO)) {
        BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStatePassed);
        return orig_bounds ? ((CGRect (*)(id, SEL))orig_bounds)(self, _cmd) : CGRectZero;
    }
    BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStateChanged);
    CGFloat w = cfgInt(@"screenWidth", 375);
    CGFloat h = cfgInt(@"screenHeight", 667);
    return CGRectMake(0, 0, w, h);
}

static IMP orig_nativeBounds = NULL;
static CGRect new_nativeBounds(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofScreen", NO)) {
        BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStatePassed);
        return orig_nativeBounds ? ((CGRect (*)(id, SEL))orig_nativeBounds)(self, _cmd) : CGRectZero;
    }
    BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStateChanged);
    CGFloat scale = (CGFloat)cfgInt(@"screenScale", 2);
    CGFloat w = (CGFloat)cfgInt(@"nativeScreenWidth",
                                cfgInt(@"screenWidth", 375) * scale);
    CGFloat h = (CGFloat)cfgInt(@"nativeScreenHeight",
                                cfgInt(@"screenHeight", 667) * scale);
    return CGRectMake(0, 0, w, h);
}

static IMP orig_scale = NULL;
static CGFloat new_scale(id self, SEL _cmd) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofScreen", NO)) {
        BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStatePassed);
        return orig_scale ? ((CGFloat (*)(id, SEL))orig_scale)(self, _cmd) : 2.0;
    }
    BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStateChanged);
    return (CGFloat)cfgInt(@"screenScale", 2);
}

// 剩余空间用总一键记下的百分比。旧配置没有这个数时，按容量算出一个固定比例，不再是刚好一半。
static long long bds_disk_free_bytes(long long diskSize) {
    NSInteger pct = cfgInt(@"diskFreePercent", 0);
    if (pct < 8 || pct > 92 || pct == 50) {
        long long gb = diskSize / (1024LL * 1024LL * 1024LL);
        pct = 23 + (int)(gb % 41);
        if (pct == 50) pct = 37;
    }
    return diskSize * (long long)pct / 100;
}

#pragma mark - 【一、基础】NSFileManager 磁盘总容量 Hook

static IMP orig_attributesOfFileSystemForPath = NULL;
static NSDictionary *new_attributesOfFileSystemForPath(id self, SEL _cmd, id path, NSError **error) {
    typedef NSDictionary *(*FileSystemAttributesIMP)(id, SEL, NSString *, NSError **);
    NSDictionary *orig = orig_attributesOfFileSystemForPath
        ? ((FileSystemAttributesIMP)orig_attributesOfFileSystemForPath)(self, _cmd, path, error)
        : nil;
    if (!orig || !cfgBool(@"enabled", NO) || !cfgBool(@"spoofStorage", NO)) {
        BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStatePassed);
        return orig;
    }
    BDS_DIAG_RECORD(g_diagScreenStorage, BDSDiagStateChanged);
    NSMutableDictionary *m = [orig mutableCopy];
    long long diskSize = cfgInt(@"diskSize", 64) * 1024LL * 1024LL * 1024LL;
    m[NSFileSystemSize] = @(diskSize);
    m[NSFileSystemFreeSize] = @(bds_disk_free_bytes(diskSize));
    return m;
}

#pragma mark - 【四、王级】百度 SDK 身份 Hook

static NSRecursiveLock *g_baiduLock = nil;
static NSMutableDictionary<NSString *, NSValue *> *g_baiduOrigImps = nil;
static NSMutableSet<NSString *> *g_baiduHookedKeys = nil;
// impKey(ClassName.selector.C/I) -> 锁定槽位（cuid/iid/mtjNewCuid/ppaCuid/utdid/...）
static NSMutableDictionary<NSString *, NSString *> *g_baiduSlotForImp = nil;

#pragma mark - 【五、神级】百度 CUID 五件套容器隔离（v10.27.04）
//
// 根因：真正的主 CUID 是 51 位、存于共享钥匙串 key com.baidu.baidumobile.mainCUID
// （access group B83JBVZ6M5.com.baidu.baidumobile.cuid）。7.17.0 里所有 delete CUID
// 的 SDK 方法都是空壳，无法用 SDK API 删除；Crane 共享 keychain 使"删容器重建"后
// 旧 CUID 残留，新号继承旧设备前科被关联。旧 hook 的 5 个类名（CuidSDK/MobStat/
// UTDIDModule/DeviceIdentifierFetcher 等）在 7.17.0 全部不存在，只改了 40 位私有废弃值。
//
// 做法（不自己造 CUID，避免 A-P 后缀/校验被服务器拒）：
//   1) 新容器/新随机首次启动、且在 SDK 读到 CUID 之前，用 SecItemDelete 物理清空整个
//      CUID 共享组（含 cuidsdkSeedid），让 SDK 像全新安装一样自然重新生成合法 51 位 CUID。
//   2) hook 7.17.0 真实存在的 CUID/UTDID 输出类；首次调原 IMP 拿到 SDK 生成的新值，
//      校验长度后锁定到容器（Documents/bds_cuid_lock.plist，随 Crane 容器隔离），之后固定返回。
//   3) isDeviceCloned 固定 NO。
// 不 hook 通用 SecItem 读取，只在启动早期一次性 SecItemDelete（正常 API，不闪退）。

// bds_udid_value 定义在后面的"容器 UDID"段，这里前向声明。
static NSString *bds_udid_value(void);

static NSString *const kBDSCuidAccessGroup = @"B83JBVZ6M5.com.baidu.baidumobile.cuid";

// BaiduMTJNewCUID（统计 CUID）不走钥匙串，存于 named UIPasteboard；该剪贴板由系统
// 统一管理、跨 Crane 容器共享，删容器重建后旧值仍在。二进制确认 +cuid 先读剪贴板，
// 为空才回退取 BaiduMtjCuidSDK.cuid（已 hook 的新主 CUID）并写回剪贴板。
static NSString *const kBDSMTJPasteboardName = @"com.baidu.mtj.pasteboard.cuid.name";
static NSString *const kBDSMTJPasteboardType = @"com.baidu.mtj.pasteboard.cuid.type";

static NSArray<NSString *> *BDSCuidKeychainKeys(void) {
    static NSArray *keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        keys = @[
            @"com.baidu.baidumobile.mainCUID",
            @"com.baidu.baidumobile.cuid",
            @"com.baidu.baidumobile.cuidPrevious",
            @"com.baidu.baidumobile.tempCUID",
            @"com.baidu.baidumobile.tempCUIDCreator",
            @"com.baidu.baidumobile.cuidDeviceInfo",
            @"com.baidu.baidumobile.cuidsdkSeedid",
            @"com.baidu.uuidPrivacy126.mainApp",
        ];
    });
    return keys;
}

// ---- 容器锁文件（Documents 随 Crane 容器隔离，新容器为空）----
static NSString *bds_cuidLockPath(void) {
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/bds_cuid_lock.plist"];
}
static NSMutableDictionary *bds_cuidLockRoot(void) {
    NSMutableDictionary *root = [NSMutableDictionary dictionaryWithContentsOfFile:bds_cuidLockPath()];
    if (![root isKindOfClass:NSMutableDictionary.class]) root = [NSMutableDictionary dictionary];
    return root;
}
static void bds_cuidLockWrite(NSDictionary *root) {
    if (root) [root writeToFile:bds_cuidLockPath() atomically:YES];
}
// 一键随机后调用：删掉锁文件，下次启动重新清空钥匙串、重新捕获。
static void bds_cuidLockInvalidate(void) {
    [[NSFileManager defaultManager] removeItemAtPath:bds_cuidLockPath() error:nil];
}

// ---- 内存槽位（slot -> 锁定值）----
static NSMutableDictionary<NSString *, NSString *> *g_cuidSlots = nil;
static NSString *g_cuidResetUDID = nil;
static NSString *g_cuidBeforeReset = nil;
static NSMutableString *g_cuidResetLog = nil;
static NSMutableString *g_mtjPasteboardLog = nil;
static BOOL g_cuidResetRanThisLaunch = NO;

static OSStatus (*bds_realSecItemDelete)(CFDictionaryRef) = NULL;
static OSStatus (*bds_realSecItemCopyRaw)(CFDictionaryRef, CFTypeRef *) = NULL;
static void bds_ensureSecFns(void) {
    if (!bds_realSecItemDelete)
        bds_realSecItemDelete = (OSStatus (*)(CFDictionaryRef))dlsym(RTLD_NEXT, "SecItemDelete");
    if (!bds_realSecItemDelete)
        bds_realSecItemDelete = (OSStatus (*)(CFDictionaryRef))dlsym(RTLD_DEFAULT, "SecItemDelete");
    if (!bds_realSecItemCopyRaw)
        bds_realSecItemCopyRaw = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemCopyMatching");
    if (!bds_realSecItemCopyRaw)
        bds_realSecItemCopyRaw = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_DEFAULT, "SecItemCopyMatching");
}

static void bds_cuidEnsureSlots(void) {
    if (g_cuidSlots) return;
    NSMutableDictionary *root = bds_cuidLockRoot();
    id rid = root[@"resetUDID"];
    g_cuidResetUDID = [rid isKindOfClass:NSString.class] ? rid : nil;
    id slots = root[@"slots"];
    g_cuidSlots = [([slots isKindOfClass:NSDictionary.class] ? slots : @{}) mutableCopy];
    if (!g_cuidSlots) g_cuidSlots = [NSMutableDictionary dictionary];
}

// 读一个共享钥匙串字符串（重置前对比用；access group 固定，account/service 都试）。
static NSString *bds_readSharedString(NSString *key) {
    if (!bds_realSecItemCopyRaw || !key.length) return nil;
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];
    for (id cls in classes) {
        for (int variant = 0; variant < 3; variant++) {
            NSMutableDictionary *q = [NSMutableDictionary dictionary];
            q[(__bridge id)kSecClass] = cls;
            q[(__bridge id)kSecAttrAccessGroup] = kBDSCuidAccessGroup;
            q[(__bridge id)kSecReturnData] = @YES;
            q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
            if (variant == 0) q[(__bridge id)kSecAttrAccount] = key;
            else if (variant == 1) q[(__bridge id)kSecAttrService] = key;
            else { q[(__bridge id)kSecAttrAccount] = key; q[(__bridge id)kSecAttrService] = key; }
            CFTypeRef result = NULL;
            OSStatus st = bds_realSecItemCopyRaw((__bridge CFDictionaryRef)q, &result);
            if (st == errSecSuccess && result) {
                NSString *text = nil;
                if (CFGetTypeID(result) == CFDataGetTypeID())
                    text = [[NSString alloc] initWithData:(__bridge NSData *)result encoding:NSUTF8StringEncoding];
                else if (CFGetTypeID(result) == CFStringGetTypeID())
                    text = [(__bridge NSString *)result copy];
                CFRelease(result);
                if (text.length) return text;
            }
        }
    }
    return nil;
}

static void bds_cuidDelete(NSString *tag, NSDictionary *query) {
    if (!bds_realSecItemDelete) return;
    OSStatus st = bds_realSecItemDelete((__bridge CFDictionaryRef)query);
    [g_cuidResetLog appendFormat:@"%@=%d ", tag, (int)st];
}

// 物理清空 CUID 共享钥匙串组（cuid/iid 相关；不删 org.OpenUDID）。
// 子开关：主 CUID 或 IID 任一启用时由 bds_cuidResetIfNeeded 调用。
static void bds_cuidPurgeCUIDKeychain(void) {
    if (!g_cuidResetLog) g_cuidResetLog = [NSMutableString string];
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];

    // 1) 按 access group 整组删（generic / internet；org.OpenUDID 不在本组，不会被删）
    int ci = 0;
    for (id cls in classes) {
        bds_cuidDelete([NSString stringWithFormat:@"grp%d", ci++],
            @{(__bridge id)kSecClass: cls,
              (__bridge id)kSecAttrAccessGroup: kBDSCuidAccessGroup});
    }
    // 2) 按具体 key 逐个兜底（account / service 各试），防止组级删除未命中
    for (NSString *key in BDSCuidKeychainKeys()) {
        NSString *tag = [[key componentsSeparatedByString:@"."] lastObject] ?: key;
        for (id cls in classes) {
            bds_cuidDelete([tag stringByAppendingString:@".a"],
                @{(__bridge id)kSecClass: cls,
                  (__bridge id)kSecAttrAccessGroup: kBDSCuidAccessGroup,
                  (__bridge id)kSecAttrAccount: key});
            bds_cuidDelete([tag stringByAppendingString:@".s"],
                @{(__bridge id)kSecClass: cls,
                  (__bridge id)kSecAttrAccessGroup: kBDSCuidAccessGroup,
                  (__bridge id)kSecAttrService: key});
        }
    }
}

// 只删 UTDID（阿里 OpenUDID，service 通常为 org.OpenUDID；与 CUID 组独立）。
// 子开关：UTDID 启用时由 bds_cuidResetIfNeeded 调用。
static void bds_cuidPurgeUTDIDKeychain(void) {
    if (!g_cuidResetLog) g_cuidResetLog = [NSMutableString string];
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];
    for (id cls in classes) {
        bds_cuidDelete(@"utdid.s",
            @{(__bridge id)kSecClass: cls, (__bridge id)kSecAttrService: @"org.OpenUDID"});
    }
}

// 清空 BaiduMTJNewCUID 的 named 剪贴板（跨容器共享）。在 SDK 首次调 +cuid 时由 hook
// 调用：此时 UIKit 已就绪，且时机严格早于原 IMP 读到旧值。清空后原 IMP 读剪贴板为空，
// 回退取 BaiduMtjCuidSDK.cuid（本容器已换新的主 CUID）并自然写回，从而重生为新值。
// 每次进程启动只清一次。
static void bds_cuidPurgeMTJPasteboard(void) {
    if (g_mtjPasteboardLog) return;
    g_mtjPasteboardLog = [NSMutableString string];
    @try {
        Class PB = objc_getClass("UIPasteboard");
        SEL getSel = NSSelectorFromString(@"pasteboardWithName:create:");
        if (!PB || ![PB respondsToSelector:getSel]) {
            [g_mtjPasteboardLog appendString:@"UIPasteboard类/方法不可用"];
            return;
        }
        UIPasteboard *(*getPB)(id, SEL, NSString *, BOOL) =
            (UIPasteboard *(*)(id, SEL, NSString *, BOOL))[PB methodForSelector:getSel];
        UIPasteboard *pb = getPB(PB, getSel, kBDSMTJPasteboardName, NO);  // create:NO，不新建
        if (!pb) {
            [g_mtjPasteboardLog appendString:@"无该named剪贴板(本来就干净)"];
            return;
        }
        NSUInteger beforeLen = 0, afterLen = 0;
        @try {
            NSData *before = [pb dataForPasteboardType:kBDSMTJPasteboardType];
            beforeLen = before.length;
        } @catch (NSException *e) {}
        // 1) 整体清空该 named pasteboard
        @try { [pb setItems:@[]]; } @catch (NSException *e) {}
        // 2) 兜底：把该 type 覆盖成空 data（MTJ 解档空数据返回 nil，等同未命中）
        @try { [pb setData:[NSData data] forPasteboardType:kBDSMTJPasteboardType]; } @catch (NSException *e) {}
        @try {
            NSData *after = [pb dataForPasteboardType:kBDSMTJPasteboardType];
            afterLen = after.length;
        } @catch (NSException *e) {}
        [g_mtjPasteboardLog appendFormat:@"MTJ剪贴板 清前len=%lu→清后len=%lu%@",
            (unsigned long)beforeLen, (unsigned long)afterLen,
            (afterLen == 0) ? @" ★已清空" : @" ★仍有残留"];
    } @catch (NSException *e) {
        [g_mtjPasteboardLog appendFormat:@"MTJ剪贴板清理异常:%@", e.name];
    }
}

// 某 slot 的子开关是否启用：cuidPrevious 跟随主 cuid；5 个子项没写过时默认关。
static BOOL bds_cuidSlotChildActive(NSString *slot) {
    if ([slot isEqualToString:@"cuidPrevious"]) slot = @"cuid";
    if (!slot.length) return NO;
    static NSSet *known;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ known = [NSSet setWithArray:BDSCuidSlotKeys()]; });
    if (![known containsObject:slot]) return NO;
    return cfgBool(BDSCuidChildKeyForSlot(slot), NO);
}

static NSMutableString *g_bdsExtraPurgeLog = nil;

static void bds_extraDelete(NSString *tag, NSDictionary *query) {
    if (!bds_realSecItemDelete || !tag.length || !query) return;
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    OSStatus st = bds_realSecItemDelete((__bridge CFDictionaryRef)query);
    [g_bdsExtraPurgeLog appendFormat:@"%@=%d ", tag, (int)st];
}

// OpenUDID 的 100 个剪贴板槽。广告唯一号和语音身份读的就是这套。
static void bds_purgeOpenUDIDSlots(void) {
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    Class PB = objc_getClass("UIPasteboard");
    SEL getSel = NSSelectorFromString(@"pasteboardWithName:create:");
    if (!PB || ![PB respondsToSelector:getSel]) {
        [g_bdsExtraPurgeLog appendString:@"OpenUDID槽=剪贴板还不可用 "];
        return;
    }
    typedef UIPasteboard *(*BDSGetPB)(id, SEL, NSString *, BOOL);
    BDSGetPB getPB = (BDSGetPB)[PB methodForSelector:getSel];
    int had = 0, cleared = 0;
    for (int i = 0; i < 100; i++) {
        @try {
            NSString *name = [NSString stringWithFormat:@"org.OpenUDID.slot.%d", i];
            UIPasteboard *pb = getPB(PB, getSel, name, NO);
            if (!pb) continue;
            NSUInteger n = 0;
            @try { n = pb.numberOfItems; } @catch (NSException *e) {}
            if (n == 0) continue;
            had++;
            @try { [pb setItems:@[]]; } @catch (NSException *e) {}
            NSUInteger left = 1;
            @try { left = pb.numberOfItems; } @catch (NSException *e) {}
            if (left == 0) cleared++;
        } @catch (NSException *e) {}
    }
    [g_bdsExtraPurgeLog appendFormat:@"OpenUDID槽 有内容=%d 已清空=%d ", had, cleared];
}

// 上次登录：钥匙串组和 App Group 里探针读到的那几个键。
static void bds_purgeShareLogin(void) {
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];
    for (id cls in classes) {
        bds_extraDelete(@"share.grp", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrAccessGroup: @"B83JBVZ6M5.com.baidu.shareLoginAccount"
        });
        bds_extraDelete(@"share.svc", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"sapi_share_login_model_service"
        });
    }
    NSUserDefaults *suite = [[NSUserDefaults alloc] initWithSuiteName:@"group.com.baidu.BaiduMobileInfo"];
    NSArray *keys = @[
        @"SAPI_LOCAL_LOGINMODEL", @"SAPI_CURRENT_LOGINMODEL",
        @"SAPI_LOCAL_STOKEN", @"SAPI_LOCAL_PTOKEN", @"sapi_login_history_model",
        @"SAPI_SHARE_GROUP_SERVER_CONFIG",
        @"BNPush_appid", @"BNPush_cacheCuid", @"BNPush_channelid",
        @"BNPush_cuid", @"BNPush_status", @"BNPush_token",
        @"kBBAUserGrowthRightsQueryParamsKey", @"key_ios_app_group_rights",
        @"rights_user_type", @"kAppGroupsIncognitoMode",
        @"kLocationIPHistoryInfoForWidget"
    ];
    int removed = 0;
    for (NSString *key in keys) {
        if ([suite objectForKey:key] == nil) continue;
        [suite removeObjectForKey:key];
        removed++;
    }
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    [g_bdsExtraPurgeLog appendFormat:@"AppGroup键清掉=%d ", removed];
}

// sf_zid 前面那个安全模块的钥匙串。按探针读到的 service 删。
static void bds_purgeSsdkKeychain(void) {
    NSArray *pairs = @[
        @[@"SDKUID", @"iOSSSDK_SDKUID_Service"],
        @[@"SDKUIDCD", @"iOSSSDK_SDKUID_Service_CD"],
        @[@"Magic", @"iOSSSDK_Magic_Service"],
        @[@"Backup", @"iOSSSDK_BackupRecover_Service"],
        @[@"SASDK", @"SASDKUUID_Service"]
    ];
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];
    for (NSArray *pair in pairs) {
        NSString *tag = pair[0];
        NSString *service = pair[1];
        for (id cls in classes) {
            bds_extraDelete(tag, @{
                (__bridge id)kSecClass: cls,
                (__bridge id)kSecAttrService: service
            });
        }
    }
    bds_extraDelete(@"SDKUIDCD.g", @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"iOSSSDK_SDKUID_Service_CD",
        (__bridge id)kSecAttrAccessGroup: @"B83JBVZ6M5."
    });
}

// 探针见过、12.5.92 没删的四条。vipPurchase_ 后面的数字跟着登录号变，按前缀删。
static void bds_purgeNamedLeftovers(void) {
    NSArray *classes = @[(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword];
    for (id cls in classes) {
        bds_extraDelete(@"MTJ", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"BaiduMtjId1",
            (__bridge id)kSecAttrAccount: @"BaiduMtjId1",
            (__bridge id)kSecAttrAccessGroup: @"B83JBVZ6M5.com.baidu.mtjgroup"
        });
        bds_extraDelete(@"Push", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"kBDPushKeychainServiceName",
            (__bridge id)kSecAttrAccount: @"kBDPushKeychainAccount"
        });
        bds_extraDelete(@"openuid", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"baiduopenuid",
            (__bridge id)kSecAttrAccount: @"baiduopenuid"
        });
        bds_extraDelete(@"feedback", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"com.userfeedback.customkey.service",
            (__bridge id)kSecAttrAccount: @"com.userfeedback.customkey.account.source"
        });
        // 探针盘点里有一条 tempCUID 落在 netdisk 组，按服务名再删一次。
        bds_extraDelete(@"tempCUID", @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"com.baidu.baidumobile.tempCUID"
        });
    }
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    if (!bds_realSecItemCopyRaw || !bds_realSecItemDelete) {
        [g_bdsExtraPurgeLog appendString:@"vip清掉=钥匙串还不可用 "];
        return;
    }
    int removed = 0;
    for (id cls in classes) {
        NSDictionary *query = @{
            (__bridge id)kSecClass: cls,
            (__bridge id)kSecAttrService: @"com.baidu.BaiduMobileInfo",
            (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitAll,
            (__bridge id)kSecReturnAttributes: @YES,
            (__bridge id)kSecReturnData: @NO
        };
        CFTypeRef result = NULL;
        OSStatus st = bds_realSecItemCopyRaw((__bridge CFDictionaryRef)query, &result);
        if (st != errSecSuccess || !result) {
            if (result) CFRelease(result);
            continue;
        }
        NSArray *items = nil;
        if (CFGetTypeID(result) == CFArrayGetTypeID()) {
            items = (__bridge NSArray *)result;
        } else if (CFGetTypeID(result) == CFDictionaryGetTypeID()) {
            items = @[ (__bridge NSDictionary *)result ];
        }
        for (id item in items) {
            if (![item isKindOfClass:NSDictionary.class]) continue;
            NSString *account = ((NSDictionary *)item)[(__bridge id)kSecAttrAccount];
            if (![account isKindOfClass:NSString.class] || ![account hasPrefix:@"vipPurchase_"]) continue;
            bds_extraDelete(@"vip.st", @{
                (__bridge id)kSecClass: cls,
                (__bridge id)kSecAttrService: @"com.baidu.BaiduMobileInfo",
                (__bridge id)kSecAttrAccount: account
            });
            removed++;
        }
        CFRelease(result);
    }
    [g_bdsExtraPurgeLog appendFormat:@"vip清掉=%d ", removed];
}

// App Group 里探针见到的文件。删掉组内业务文件，系统元数据留下。
static void bds_purgeAppGroupFiles(void) {
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    NSURL *root = nil;
    @try {
        root = [NSFileManager.defaultManager
            containerURLForSecurityApplicationGroupIdentifier:@"group.com.baidu.BaiduMobileInfo"];
    } @catch (NSException *e) {}
    if (!root) {
        [g_bdsExtraPurgeLog appendString:@"AppGroup文件=路径空 "];
        return;
    }
    NSArray *names = @[
        @"baidubox.rdb",
        @"BaiduBoxApp/BBAprivacy.plist",
        @"BaiduBoxApp/BBAweather.plist",
        @"Library/Preferences/group.com.baidu.BaiduMobileInfo.plist"
    ];
    int removed = 0;
    for (NSString *rel in names) {
        NSString *path = [root.path stringByAppendingPathComponent:rel];
        NSError *err = nil;
        if (![NSFileManager.defaultManager fileExistsAtPath:path]) continue;
        if ([NSFileManager.defaultManager removeItemAtPath:path error:&err]) removed++;
    }
    [g_bdsExtraPurgeLog appendFormat:@"AppGroup文件清掉=%d ", removed];
}

// Cookie 和网站数据。删容器数据清不掉这两类。
static void bds_purgeCookies(void) {
    if (!g_bdsExtraPurgeLog) g_bdsExtraPurgeLog = [NSMutableString string];
    NSHTTPCookieStorage *store = NSHTTPCookieStorage.sharedHTTPCookieStorage;
    NSArray *cookies = [store.cookies copy] ?: @[];
    for (NSHTTPCookie *cookie in cookies) {
        @try { [store deleteCookie:cookie]; } @catch (NSException *e) {}
    }
    [g_bdsExtraPurgeLog appendFormat:@"Cookie清掉=%lu ", (unsigned long)cookies.count];

    WKWebsiteDataStore *wk = WKWebsiteDataStore.defaultDataStore;
    NSSet *types = [NSSet setWithArray:@[
        WKWebsiteDataTypeCookies,
        WKWebsiteDataTypeDiskCache,
        WKWebsiteDataTypeMemoryCache,
        WKWebsiteDataTypeLocalStorage,
        WKWebsiteDataTypeSessionStorage,
        WKWebsiteDataTypeIndexedDBDatabases,
        WKWebsiteDataTypeWebSQLDatabases
    ]];
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    __block NSUInteger records = 0;
    [wk fetchDataRecordsOfTypes:types completionHandler:^(NSArray<WKWebsiteDataRecord *> *list) {
        records = list.count;
        if (list.count == 0) {
            dispatch_semaphore_signal(sem);
            return;
        }
        [wk removeDataOfTypes:types forDataRecords:list completionHandler:^{
            dispatch_semaphore_signal(sem);
        }];
    }];
    if (dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC)) != 0) {
        [g_bdsExtraPurgeLog appendString:@"网站数据=超时 "];
    } else {
        [g_bdsExtraPurgeLog appendFormat:@"网站数据清掉=%lu ", (unsigned long)records];
    }
}

// 新容器首次启动（总开关开）：按子开关清空对应共享存储，让 SDK 自然重生。
static void bds_cuidResetIfNeeded(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        @autoreleasepool {
            // 总开关：设备标识(CUID)隔离。默认关，在极速自己的面板里手动开。
            if (!cfgBool(@"cuidIsolation", NO)) return;
            bds_ensureSecFns();
            bds_cuidEnsureSlots();
            NSString *udid = bds_udid_value();
            if (!udid.length) return;

            if (g_cuidResetUDID.length && [g_cuidResetUDID isEqualToString:udid]) {
                return;  // 本容器已重置过，保持稳定
            }
            // 按子开关选择要清空的共享存储：
            //   主 CUID / IID 任一开 → 删 CUID 组（它们物理上共用一套钥匙串，一起重生）；
            //   UTDID 开 → 删 org.OpenUDID；
            //   统计 CUID 走 named 剪贴板（hook 首次捕获时清）、PPA 运行时计算，均不在此删。
            g_cuidBeforeReset = bds_readSharedString(@"com.baidu.baidumobile.mainCUID");
            if (bds_cuidSlotChildActive(@"cuid") || bds_cuidSlotChildActive(@"iid"))
                bds_cuidPurgeCUIDKeychain();
            if (bds_cuidSlotChildActive(@"utdid"))
                bds_cuidPurgeUTDIDKeychain();
            bds_purgeShareLogin();
            bds_purgeSsdkKeychain();
            bds_purgeOpenUDIDSlots();
            bds_purgeNamedLeftovers();
            bds_purgeAppGroupFiles();
            bds_purgeCookies();
            // 只清"要重新隔离"的子项锁定值；未选中的子项保持原锁定（透传/不隔离）。
            for (NSString *slot in BDSCuidSlotKeys()) {
                if (bds_cuidSlotChildActive(slot)) [g_cuidSlots removeObjectForKey:slot];
            }
            [g_cuidSlots removeObjectForKey:@"cuidPrevious"];  // 跟随主 cuid
            NSMutableDictionary *newRoot = [NSMutableDictionary dictionary];
            newRoot[@"resetUDID"] = udid;
            newRoot[@"slots"] = g_cuidSlots;
            bds_cuidLockWrite(newRoot);
            g_cuidResetUDID = udid;
            g_cuidResetRanThisLaunch = YES;
        }
    });
}

// 各 slot 合法长度（不合法不锁，下次再捕获）。
static BOOL bds_cuidSlotValid(NSString *slot, NSString *value) {
    if (![value isKindOfClass:NSString.class] || !value.length) return NO;
    if ([value rangeOfString:@" "].location != NSNotFound) return NO;
    if ([slot isEqualToString:@"utdid"]) return value.length == 36;
    if ([slot isEqualToString:@"ppaCuid"]) return value.length == 32;
    return value.length == 51;
}

// hook 统一出口：已锁定固定返回容器值；首次调原 IMP 拿 SDK 自然值，合法后锁定。
static NSString *new_baidu_string_sync(id self, SEL _cmd) {
    BOOL isClassMethod = object_isClass(self);
    NSString *className = isClassMethod ? NSStringFromClass(self) : NSStringFromClass([self class]);
    NSString *impKey = [NSString stringWithFormat:@"%@.%@.%@",
                        className, NSStringFromSelector(_cmd),
                        isClassMethod ? @"C" : @"I"];

    [g_baiduLock lock];
    NSValue *origValue = g_baiduOrigImps[impKey];
    NSString *slot = g_baiduSlotForImp[impKey];

    if (!cfgBool(@"cuidIsolation", NO) || !bds_cuidSlotChildActive(slot) || !origValue || !slot.length) {
        [g_baiduLock unlock];
        BDS_DIAG_RECORD(g_diagBaiduSDK, BDSDiagStatePassed);
        if (origValue) {
            IMP orig = [origValue pointerValue];
            return ((NSString *(*)(id, SEL))orig)(self, _cmd);
        }
        return nil;
    }

    bds_cuidEnsureSlots();

    // 已锁定：固定返回容器值
    NSString *locked = g_cuidSlots[slot];
    if (locked.length) {
        [g_baiduLock unlock];
        BDS_DIAG_RECORD(g_diagBaiduSDK, BDSDiagStateChanged);
        return locked;
    }

    // MTJ 新 CUID 存跨容器共享剪贴板：首次捕获前先清剪贴板，逼原 IMP 读空→回退到
    // BaiduMtjCuidSDK.cuid（本容器已换新的主 CUID）→ 自然重生并写回，再被本 hook 捕获锁定。
    if ([slot isEqualToString:@"mtjNewCuid"]) {
        bds_cuidPurgeMTJPasteboard();
    }

    // 首次：调原 IMP 拿 SDK 自然值（g_baiduLock 是递归锁，原 IMP 内部再入 hook 不会死锁）
    IMP orig = [origValue pointerValue];
    id result = ((id (*)(id, SEL))orig)(self, _cmd);

    NSString *out = nil;
    if ([result isKindOfClass:NSString.class]) {
        if (bds_cuidSlotValid(slot, (NSString *)result)) {
            [g_cuidSlots setObject:(NSString *)result forKey:slot];
            NSMutableDictionary *root = bds_cuidLockRoot();
            root[@"resetUDID"] = g_cuidResetUDID ?: bds_udid_value();
            root[@"slots"] = g_cuidSlots;
            bds_cuidLockWrite(root);
            BDS_DIAG_RECORD(g_diagBaiduSDK, BDSDiagStateChanged);
        } else {
            BDS_DIAG_RECORD(g_diagBaiduSDK, BDSDiagStatePassed);
        }
        out = (NSString *)result;
    }
    [g_baiduLock unlock];
    return out;
}

// 自检面板：CUID 容器隔离状态（供 showDeviceIDProbe 调用）。
static NSString *bds_cuidDiagnosticsString(void) {
    NSMutableString *m = [NSMutableString string];
    [m appendString:@"\n========== 五、神级 · CUID 容器隔离（补丁 v12.08.02）=========="];
    bds_cuidEnsureSlots();
    [m appendFormat:@"\nCUID隔离总开关: %@", cfgBool(@"cuidIsolation", NO) ? @"开 ★" : @"关（未隔离，仅透传）"];
    // 5 个子开关状态（设备标识页控制；没写过默认关）
    [m appendString:@"\n子项选择:"];
    for (NSString *slot in BDSCuidSlotKeys()) {
        [m appendFormat:@"\n  %@: %@", slot, bds_cuidSlotChildActive(slot) ? @"开" : @"关（透传）"];
    }
    [m appendFormat:@"\n当前容器UDID: %@", bds_udid_value()];
    [m appendFormat:@"\n已重置标记: %@", g_cuidResetUDID ?: @"(无)"];
    [m appendFormat:@"\n本次启动是否执行重置: %@", g_cuidResetRanThisLaunch ? @"是 ★已清空并重生" : @"否(沿用本容器已锁定值)"];
    [m appendFormat:@"\n重置前主CUID: %@", g_cuidBeforeReset ?: @"(本次未重置 / 没读到残留)"];
    [m appendFormat:@"\nSecItemDelete结果: %@", g_cuidResetLog.length ? g_cuidResetLog : @"(本次未执行)"];
    [m appendFormat:@"\n[OSStatus 0=成功, -25300=无此项(也属正常)]"];
    [m appendFormat:@"\n%@", g_mtjPasteboardLog.length ? g_mtjPasteboardLog : @"MTJ剪贴板: (SDK尚未读取MTJ CUID, 读取前会先清)"];
    [m appendFormat:@"\n额外清理: %@", g_bdsExtraPurgeLog.length ? g_bdsExtraPurgeLog : @"(本次未执行)"];
    for (NSString *slot in @[@"cuid", @"cuidPrevious", @"iid", @"mtjNewCuid", @"ppaCuid", @"utdid"]) {
        NSString *v = g_cuidSlots[slot];
        [m appendFormat:@"\n[%@] len=%lu %@", slot, (unsigned long)v.length,
            v ?: @"(尚未捕获/SDK还没生成)"];
    }
    Class c = objc_getClass("BBACuidSDK");
    if (c && [c respondsToSelector:NSSelectorFromString(@"isDeviceCloned")]) {
        @try {
            BOOL cloned = ((BOOL(*)(id,SEL))[c methodForSelector:NSSelectorFromString(@"isDeviceCloned")])
                          (c, NSSelectorFromString(@"isDeviceCloned"));
            [m appendFormat:@"\nisDeviceCloned 实测 = %@", cloned ? @"YES ★异常" : @"NO（正常）"];
        } @catch (NSException *e) {
            [m appendFormat:@"\nisDeviceCloned 实测 = [异常 %@]", e.name];
        }
    }
    return m;
}

static BOOL bds_isSafeSyncMethod(Method m) {
    if (!m) return NO;
    if (method_getNumberOfArguments(m) != 2) return NO;
    char retType[16];
    method_getReturnType(m, retType, sizeof(retType));
    return retType[0] == '@';
}

// 只 hook 无参、返回对象的类方法（这些 CUID/UTDID 出口在 7.17.0 全是 + 类方法）。
static void bds_tryHookMethodWithSlot(Class cls, SEL sel, NSString *slot) {
    if (!cls || !slot.length) return;
    NSString *className = NSStringFromClass(cls);
    NSString *key = [NSString stringWithFormat:@"%@.%@.C", className, NSStringFromSelector(sel)];

    [g_baiduLock lock];
    if ([g_baiduHookedKeys containsObject:key]) {
        [g_baiduLock unlock];
        return;
    }
    Method m = class_getClassMethod(cls, sel);
    if (!m || !bds_isSafeSyncMethod(m)) {
        [g_baiduLock unlock];
        return;
    }
    Class meta = object_getClass(cls);
    IMP oldImp = class_replaceMethod(meta, sel, (IMP)new_baidu_string_sync,
                                     method_getTypeEncoding(m));
    if (!oldImp) oldImp = method_getImplementation(m);
    [g_baiduOrigImps setObject:[NSValue valueWithPointer:oldImp] forKey:key];
    [g_baiduSlotForImp setObject:slot forKey:key];
    [g_baiduHookedKeys addObject:key];
    [g_baiduLock unlock];
}

// isDeviceCloned：cuidIsolation 开启时固定返回 NO，关闭时透传原实现。
static BOOL bds_new_isDeviceCloned(id self, SEL _cmd) {
    if (cfgBool(@"cuidIsolation", NO)) return NO;
    NSString *className = object_isClass(self) ? NSStringFromClass(self) : NSStringFromClass([self class]);
    NSString *key = [NSString stringWithFormat:@"%@.isDeviceCloned.C", className];
    IMP orig = NULL;
    [g_baiduLock lock];
    NSValue *origValue = g_baiduOrigImps[key];
    if (origValue) orig = [origValue pointerValue];
    [g_baiduLock unlock];
    return orig ? ((BOOL (*)(id, SEL))orig)(self, _cmd) : NO;
}
static void bds_hookIsDeviceCloned(NSString *className) {
    if (!cfgBool(@"cuidIsolation", NO)) return;
    Class cls = objc_getClass(className.UTF8String);
    if (!cls) return;
    SEL sel = sel_registerName("isDeviceCloned");
    NSString *key = [NSString stringWithFormat:@"%@.isDeviceCloned.C", className];
    [g_baiduLock lock];
    if ([g_baiduHookedKeys containsObject:key]) {
        [g_baiduLock unlock];
        return;
    }
    Method m = class_getClassMethod(cls, sel);
    if (!m) {
        [g_baiduLock unlock];
        return;
    }
    char ret[8] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (ret[0] != 'B' && ret[0] != 'c') {
        [g_baiduLock unlock];
        return;
    }
    IMP oldImp = class_replaceMethod(object_getClass(cls), sel, (IMP)bds_new_isDeviceCloned,
                                     method_getTypeEncoding(m));
    if (!oldImp) oldImp = method_getImplementation(m);
    [g_baiduOrigImps setObject:[NSValue valueWithPointer:oldImp] forKey:key];
    [g_baiduHookedKeys addObject:key];
    [g_baiduLock unlock];
}

// 7.17.0 实测存在的真实类（Mach-O ObjC 元数据解析确认，非旧版猜的类名）。
// 每组：slot(锁定槽位) + 该槽位要 hook 的无参类方法。
static NSArray<NSDictionary *> *bds_baiduTargets(void) {
    static NSArray *targets;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSArray *cuidSels = @[@"cuid", @"cuidFromStorage", @"cuidAddingPercentEscapes",
                              @"readCUIDFromSharingKeyChain"];
        NSArray *iidSels = @[@"iid", @"iidForWidget"];
        targets = @[
            @{@"class": @"BBACuidSDK", @"cloned": @YES, @"groups": @[
                @{@"slot": @"cuid",         @"selectors": cuidSels},
                @{@"slot": @"cuidPrevious", @"selectors": @[@"cuidPrevious"]},
                @{@"slot": @"iid",          @"selectors": iidSels},
            ]},
            @{@"class": @"BaiduMtjCuidSDK", @"cloned": @YES, @"groups": @[
                @{@"slot": @"cuid",         @"selectors": cuidSels},
                @{@"slot": @"cuidPrevious", @"selectors": @[@"cuidPrevious"]},
                @{@"slot": @"iid",          @"selectors": iidSels},
            ]},
            @{@"class": @"BaiduMTJNewCUID", @"cloned": @NO, @"groups": @[
                @{@"slot": @"mtjNewCuid", @"selectors": @[@"cuid"]},
            ]},
            @{@"class": @"PPACUID", @"cloned": @NO, @"groups": @[
                @{@"slot": @"ppaCuid", @"selectors": @[@"cuid"]},
            ]},
            @{@"class": @"UTDIDMain", @"cloned": @NO, @"groups": @[
                @{@"slot": @"utdid", @"selectors": @[@"uniqueGlobalDeviceIdentifier"]},
            ]},
        ];
    });
    return targets;
}

static void bds_scanBaiduSDKClasses(void) {
    if (!g_baiduLock) {
        g_baiduLock = [[NSRecursiveLock alloc] init];
        g_baiduOrigImps = [NSMutableDictionary dictionary];
        g_baiduHookedKeys = [NSMutableSet set];
        g_baiduSlotForImp = [NSMutableDictionary dictionary];
    }
    bds_cuidEnsureSlots();
    for (NSDictionary *target in bds_baiduTargets()) {
        Class cls = objc_getClass([target[@"class"] UTF8String]);
        if (!cls) continue;
        for (NSDictionary *group in target[@"groups"]) {
            NSString *slot = group[@"slot"];
            for (NSString *selName in group[@"selectors"]) {
                bds_tryHookMethodWithSlot(cls, NSSelectorFromString(selName), slot);
            }
        }
        if ([target[@"cloned"] boolValue]) bds_hookIsDeviceCloned(target[@"class"]);
    }
}

static void bds_dyld_add_image_cb(const struct mach_header *mh, intptr_t vmaddr_slide) {
    (void)mh; (void)vmaddr_slide;
    // dyld 回调可能不在主线程：只投递，swizzle 一律回主队列。
    if ([NSThread isMainThread]) {
        bds_scanBaiduSDKClasses();
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{ bds_scanBaiduSDKClasses(); });
    }
}

static void installBaiduSDKHooks(void) {
    bds_scanBaiduSDKClasses();
    _dyld_register_func_for_add_image(bds_dyld_add_image_cb);
}

#pragma mark - 【四、王级】百度定向指纹 Hook（屏幕 / 灵动岛 / UA / 系统 / 机型 / Push）
// 只改探针 BDDiag2 已确认真实签名的“百度自有设备指纹出口”，UIKit(UIScreen 等)全部放行真值。
// 每个方法安装前都用 method_getTypeEncoding 验签：返回类型/参数个数/参数类型不符则跳过，绝不强 hook。
// 类方法走 metaclass；继承自父类的方法先 class_addMethod 落地本类再替换，避免改到父类。
// 所有安装只在主队列串行执行（dyld 回调仅投递到主队列），并加 os_unfair_lock，杜绝并发把 newImp 当原 IMP 的递归。
// 定向专用 profile 驱动；与基础随机参数分库存储、互不覆盖。

// ---- 定向 profile 取值（缺省给 SE3 安全兜底）----
static NSString *tg_ios_version(void) { return cfgStr(@"targetedSystemVersion", @"15.4.1"); }
static NSString *tg_ua_ios_version(void) { return cfgStr(@"targetedUASystemVersion", tg_ios_version()); }
static NSString *tg_ua_ios_under(void)   { return [tg_ua_ios_version() stringByReplacingOccurrencesOfString:@"." withString:@"_"]; }
static NSString *tg_machine(void)     { return cfgStr(@"targetedHwMachine", @"iPhone14,6"); }
static NSString *tg_marketing(void) {
    NSString *n = cfgStr(@"targetedDeviceProfileName", @"");
    if (n.length) return n;
    return cfgStr(@"marketingModel", @"iPhone");
}
static NSString *tg_push_machine(void) { return cfgStr(@"targetedPushHwMachine", tg_machine()); }
static NSString *tg_push_marketing(void) {
    return cfgStr(@"targetedPushDeviceProfileName", tg_marketing());
}
static NSInteger tg_pt_w(void)    { NSInteger v = cfgInt(@"targetedScreenWidth", 375);  return v > 0 ? v : 375; }
static NSInteger tg_pt_h(void)    { NSInteger v = cfgInt(@"targetedScreenHeight", 667); return v > 0 ? v : 667; }
static NSInteger tg_scale_i(void) { NSInteger s = cfgInt(@"targetedScreenScale", 2);    return (s == 2 || s == 3) ? s : 2; }
static NSInteger tg_px_w(void)    { NSInteger d = tg_pt_w() * tg_scale_i(); NSInteger v = cfgInt(@"targetedNativeScreenWidth", d);  return v > 0 ? v : d; }
static NSInteger tg_px_h(void)    { NSInteger d = tg_pt_h() * tg_scale_i(); NSInteger v = cfgInt(@"targetedNativeScreenHeight", d); return v > 0 ? v : d; }
static BOOL tg_notch(void)        { return tg_pt_h() >= 812; }
// 灵动岛不能用屏幕高度判断（XR/XS Max/11/12-13 PM/14 Plus 点高也>852 但不是灵动岛），必须按硬件机型号识别
static BOOL tg_is_dynamic_island(void) {
    static NSSet *island;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        island = [NSSet setWithArray:@[
            @"iPhone15,2", @"iPhone15,3",                               // 14 Pro / Pro Max
            @"iPhone15,4", @"iPhone15,5",                               // 15 / 15 Plus
            @"iPhone16,1", @"iPhone16,2",                               // 15 Pro / Pro Max
            @"iPhone17,1", @"iPhone17,2", @"iPhone17,3", @"iPhone17,4", // 16 Pro/PM/16/16 Plus
            @"iPhone18,1", @"iPhone18,2", @"iPhone18,3", @"iPhone18,4",  // 17 Pro/PM/17/Air
            @"iPhone19,2", @"iPhone19,7"                                 // 18 Pro / Pro Max
        ]]; // iPhone17,5(16e)、iPhone18,5(17e) 非灵动岛，故意不列入
    });
    return [island containsObject:cfgStr(@"targetedScreenHwMachine", tg_machine())];
}
// 状态栏按硬件代际映射，不能只按屏幕高度判断：XR/XS Max/11 系列虽高达 896pt，顶部仍是 44pt。
static NSInteger tg_status_bar(void) {
    if (!tg_notch()) return 20;
    if (tg_is_dynamic_island()) return 54;
    static NSSet *legacyNotch44, *miniNotch50;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        legacyNotch44 = [NSSet setWithArray:@[
            @"iPhone10,3", @"iPhone10,6",                              // X
            @"iPhone11,2", @"iPhone11,4", @"iPhone11,6", @"iPhone11,8", // XS/XS Max/XR
            @"iPhone12,1", @"iPhone12,3", @"iPhone12,5"              // 11/11 Pro/11 Pro Max
        ]];
        miniNotch50 = [NSSet setWithArray:@[@"iPhone13,1", @"iPhone14,4"]]; // 12 mini / 13 mini
    });
    NSString *machine = cfgStr(@"targetedScreenHwMachine", tg_machine());
    if ([legacyNotch44 containsObject:machine]) return 44;
    if ([miniNotch50 containsObject:machine]) return 50;
    return 47;
}
static NSInteger tg_safe_bottom(void){ return tg_notch() ? 34 : 0; }
static NSString *tg_bbasm_model(void){ return [NSString stringWithFormat:@"%@ <%@>", tg_marketing(), tg_machine()]; }

// 定向总开关和对应子开关同时开启时才改写；不依赖基础功能总开关。
static BOOL tg_feature_enabled(NSString *childKey) {
    return cfgBool(@"spoofBaiduTargeted", NO) &&
           cfgBool(childKey, NO);
}

// 屏幕参数单独判断：它的值由“一键基础”按抽中机型写入（与机型配套），
// 不再受“定向指纹”总开关约束。否则用户没开定向时，屏幕会停留在真机值，
// 出现“机型是 iPhone 13、屏幕却是 SE2”的不一致。
static BOOL tg_screen_enabled(void) {
    return cfgBool(@"spoofBaiduTargetedScreen", NO);
}

// UA 的 CPU 段系统号同理单独判断。
// 2026-09-30 真机诊断（探针 1.2）实测：spoofBaiduTargetedUA=1 而
// spoofBaiduTargeted=0 时，tg_feature_enabled 返回假，两个 UA 分支都不执行
// （诊断原文：rewriteUA=0 rewriteSystem=0），UA 里于是长期留着真机系统号，
// 与配置值 P2 段互相矛盾。这个开关同样由“一键基础”按抽中机型打开，
// 属于基础一致性，不该被定向总开关卡住。
static BOOL tg_ua_enabled(void) {
    return cfgBool(@"spoofBaiduTargetedUA", NO);
}

// 仅当字典里已存在该键时才覆盖，避免凭空注入百度不认识的字段
static void tg_set_if_key(NSMutableDictionary *m, NSString *k, id v) {
    if (m && k && v && m[k] != nil) m[k] = v;
}
static void tg_set_first_present(NSMutableDictionary *m, NSArray<NSString *> *keys, id v) {
    for (NSString *k in keys) { if (m[k] != nil) { m[k] = v; return; } }
}

// 正则替换模板转义：用 Apple 官方 API 正确压制 $n、\ 等模板特殊序列（手工 $$ 仍会残留 $n）
static NSString *tg_tpl_escape(NSString *s) {
    return [NSRegularExpression escapedTemplateForString:s];
}

// ---- UA 定向改写：只动 iOS 系统版本/下划线版本；不碰 Mobile/<WebKit train>、baiduboxapp App 版本、Talos/SDK 版本 ----
// 说明：UA 里的 Mobile/15E148 是 WebKit 发行列车号，不是 systemBuild（iOS15.3 真机也仍是 15E148），改成 19Hxxx 反而非法，故不处理。
static NSString *tg_rewrite_ua(NSString *ua) {
    if (![ua isKindOfClass:NSString.class] || !ua.length) return ua;
    static NSRegularExpression *rxOS, *rxP2;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        rxOS = [NSRegularExpression regularExpressionWithPattern:@"CPU iPhone OS [0-9_]+ like" options:0 error:nil];
        rxP2 = [NSRegularExpression regularExpressionWithPattern:@"\\(Baidu; P2 [0-9.]+\\)" options:0 error:nil];
    });
    NSString *out = ua;
    NSRange r = NSMakeRange(0, out.length);
    out = [rxOS stringByReplacingMatchesInString:out options:0 range:r
                                    withTemplate:tg_tpl_escape([NSString stringWithFormat:@"CPU iPhone OS %@ like", tg_ua_ios_under()])];
    r = NSMakeRange(0, out.length);
    out = [rxP2 stringByReplacingMatchesInString:out options:0 range:r
                                    withTemplate:tg_tpl_escape([NSString stringWithFormat:@"(Baidu; P2 %@)", tg_ua_ios_version()])];
    return out;
}

static NSString *tg_rewrite_ua_device_info(NSString *value) {
    if (![value isKindOfClass:NSString.class]) return value;
    NSRange delimiter=[value rangeOfString:@"_" options:NSBackwardsSearch];
    if(delimiter.location==NSNotFound || !delimiter.location) return tg_rewrite_ua(value);
    NSString *version=[value substringFromIndex:NSMaxRange(delimiter)];
    NSRegularExpression *rx=[NSRegularExpression regularExpressionWithPattern:@"^[0-9]+(?:\\.[0-9]+){1,2}$" options:0 error:nil];
    if(![rx firstMatchInString:version options:0 range:NSMakeRange(0,version.length)]) return tg_rewrite_ua(value);
    return [[value substringToIndex:NSMaxRange(delimiter)] stringByAppendingString:tg_ua_ios_version()];
}

// ---- 排查用：记录 UA 改写的实际输入/输出 ----
// 之前几轮都出现“代码看起来该生效、真机上却没变”，靠读代码定位不了。
// 这里把关键中间值记下来，由外部探针（BDSScreenProbe）直接打印，用事实代替推断。
// 只记录，不改变任何行为。
static NSMutableDictionary<NSString *, NSString *> *g_uaDebug;
static os_unfair_lock g_uaDebugLock = OS_UNFAIR_LOCK_INIT;
static void tg_ua_debug_set(NSString *key, NSString *value) {
    if (!key.length) return;
    os_unfair_lock_lock(&g_uaDebugLock);
    if (!g_uaDebug) g_uaDebug = [NSMutableDictionary dictionary];
    g_uaDebug[key] = value ?: @"(nil)";
    os_unfair_lock_unlock(&g_uaDebugLock);
}

// 给外部只读探针取值用（BDSScreenProbe 通过 dlsym 查找这个符号）。
// 只读：返回一份拷贝，调用方无法改到插件内部状态。
NSDictionary *BDSpooferUADebugSnapshot(void) {
    os_unfair_lock_lock(&g_uaDebugLock);
    NSDictionary *copy = g_uaDebug ? [g_uaDebug copy] : @{};
    os_unfair_lock_unlock(&g_uaDebugLock);
    return copy;
}

// 只替换 UA 里 CPU iPhone OS 后面那个系统号，其余（WebKit 版本、Mobile 列车号、
// 应用版本、Talos/SDK 版本、以及 (Baidu; P2 …) 段）一律不动。
//
// 为什么需要它：P2 段是百度按配置的 systemVersion 自己填的，而 CPU 段的系统号是
// 百度从真机读的。只改 osVersion / phoneModel 而不管 UA 时，同一段 UA 会同时出现
// “CPU iPhone OS 15_1” 和 “(Baidu; P2 18.7.2)” 两个不同系统号，等于自证被改过。
// 这里跟随“系统版本”改写一起生效，不需要打开“自定义 User-Agent”或“User-Agent 参数”。
static NSString *tg_rewrite_ua_cpu_only(NSString *ua) {
    if (![ua isKindOfClass:NSString.class] || !ua.length) return ua;
    static NSRegularExpression *rx;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        rx = [NSRegularExpression regularExpressionWithPattern:@"CPU iPhone OS [0-9_]+ like"
                                                      options:0 error:nil];
    });
    if (!rx) return ua;
    NSString *token = [NSString stringWithFormat:@"CPU iPhone OS %@ like", tg_ua_ios_under()];
    return [rx stringByReplacingMatchesInString:ua
                                        options:0
                                          range:NSMakeRange(0, ua.length)
                                   withTemplate:tg_tpl_escape(token)];
}

// ---- Talos platformInfo / getBasicPlatformInfo 字典改写 ----
static NSDictionary *tg_rewrite_talos(NSDictionary *orig) {
    if (![orig isKindOfClass:NSDictionary.class]) return orig;
    BOOL rewriteSystem = tg_feature_enabled(@"spoofBaiduTargetedSystem");
    BOOL rewriteModel = tg_feature_enabled(@"spoofBaiduTargetedModel");
    BOOL rewriteUA = tg_ua_enabled();
    BOOL rewriteScreen = tg_screen_enabled();
    if (!rewriteSystem && !rewriteModel && !rewriteUA && !rewriteScreen) return orig;
    NSMutableDictionary *m = [orig mutableCopy];
    // 诊断：userAgent 这个键到底在不在、是不是字符串。
    // 若不在（或被包装成别的类型），两个 UA 分支都会静默跳过 —— 这正是要排除的。
    {
        id probeUA = m[@"userAgent"];
        tg_ua_debug_set(@"0. userAgent 键",
                        probeUA ? [NSString stringWithFormat:@"%@ (%@)", NSStringFromClass([probeUA class]),
                                   [probeUA isKindOfClass:NSString.class] ? @"是字符串" : @"不是字符串"]
                                 : @"(键不存在)");
        tg_ua_debug_set(@"0. 本次原字典的键",
                        [[[orig allKeys] sortedArrayUsingSelector:@selector(compare:)]
                         componentsJoinedByString:@", "]);
    }
    if (rewriteSystem) {
        tg_set_if_key(m, @"osVersion", tg_ios_version());
    }
    if (rewriteModel) {
        tg_set_if_key(m, @"phoneModel", tg_machine());
    }
    if (rewriteUA) {
        id ua = m[@"userAgent"];
        if ([ua isKindOfClass:NSString.class]) {
            NSString *out = tg_rewrite_ua(ua);
            tg_ua_debug_set(@"A. 走到 tg_rewrite_ua（整段，含 P2）", @"是");
            tg_ua_debug_set(@"A. 输入 userAgent", ua);
            tg_ua_debug_set(@"A. 输出 userAgent", out);
            m[@"userAgent"] = out;
        } else {
            tg_ua_debug_set(@"A. 走到 tg_rewrite_ua（整段，含 P2）", @"是，但 userAgent 不是字符串");
            tg_ua_debug_set(@"A. 输入 userAgent", @"(非字符串)");
        }
    } else if (rewriteSystem) {
        // 未开“自定义/定向 UA”时，也要让 CPU 段的系统号跟上配置值，
        // 否则 UA 里会同时出现真机与配置两个系统号（P2 段已经是配置值）。
        // 只动这一个数字，不碰其余任何片段。
        id ua = m[@"userAgent"];
        if ([ua isKindOfClass:NSString.class]) {
            NSString *out = tg_rewrite_ua_cpu_only(ua);
            tg_ua_debug_set(@"B. 走到 tg_rewrite_ua_cpu_only（只改 CPU 段）", @"是");
            tg_ua_debug_set(@"B. 输入 userAgent", ua);
            tg_ua_debug_set(@"B. 输出 userAgent", out);
            m[@"userAgent"] = out;
        } else {
            tg_ua_debug_set(@"B. 走到 tg_rewrite_ua_cpu_only（只改 CPU 段）", @"是，但 userAgent 不是字符串");
            tg_ua_debug_set(@"B. 输入 userAgent", @"(非字符串)");
        }
    } else {
        tg_ua_debug_set(@"C. 两个 UA 分支都没进",
                        [NSString stringWithFormat:@"rewriteUA=%d rewriteSystem=%d",
                         (int)rewriteUA, (int)rewriteSystem]);
    }
    tg_ua_debug_set(@"汇总. 开关",
                    [NSString stringWithFormat:@"spoofBaiduTargeted=%d system=%d model=%d UA=%d screen=%d",
                     (int)cfgBool(@"spoofBaiduTargeted", NO),
                     (int)cfgBool(@"spoofBaiduTargetedSystem", NO),
                     (int)cfgBool(@"spoofBaiduTargetedModel", NO),
                     (int)cfgBool(@"spoofBaiduTargetedUA", NO),
                     (int)cfgBool(@"spoofBaiduTargetedScreen", NO)]);
    tg_ua_debug_set(@"汇总. 取到的值",
                    [NSString stringWithFormat:@"targetedSystemVersion=%@ targetedUASystemVersion=%@ tg_ua_ios_under=%@",
                     cfgStr(@"targetedSystemVersion", @"(缺)"),
                     cfgStr(@"targetedUASystemVersion", @"(缺)"),
                     tg_ua_ios_under() ?: @"(nil)"]);
    if (rewriteScreen) {
        id si = m[@"screenInfo"];
        if ([si isKindOfClass:NSDictionary.class]) {
            NSMutableDictionary *s = [si mutableCopy];
            tg_set_if_key(s, @"width", @(tg_pt_w()));
            tg_set_if_key(s, @"height", @(tg_pt_h()));
            tg_set_if_key(s, @"scale", @(tg_scale_i()));
            tg_set_first_present(s, @[@"statusBarHeight"], @(tg_status_bar()));
            tg_set_first_present(s, @[@"safeAreaTopMagrin", @"safeAreaTopMargin", @"safeTop"], @(tg_notch() ? tg_status_bar() : 0));
            tg_set_first_present(s, @[@"safeAreaBottomMagrin", @"safeAreaBottomMargin", @"safeBottom"], @(tg_safe_bottom()));
            tg_set_first_present(s, @[@"safeAreaLeftMagrin", @"safeAreaLeftMargin", @"safeLeft"], @0);
            tg_set_first_present(s, @[@"safeAreaRightMagrin", @"safeAreaRightMargin", @"safeRight"], @0);
            m[@"screenInfo"] = s;
            tg_ua_debug_set(@"屏幕. screenInfo 写入",
                            [NSString stringWithFormat:@"width=%ld height=%ld scale=%ld statusBar=%ld",
                             (long)tg_pt_w(), (long)tg_pt_h(), (long)tg_scale_i(), (long)tg_status_bar()]);
        }
        id wi = m[@"windowInfo"];
        if ([wi isKindOfClass:NSDictionary.class]) {
            NSMutableDictionary *w = [wi mutableCopy];
            tg_set_if_key(w, @"width", @(tg_pt_w()));
            tg_set_if_key(w, @"height", @(tg_pt_h()));
            m[@"windowInfo"] = w;
            tg_ua_debug_set(@"屏幕. windowInfo 写入",
                            [NSString stringWithFormat:@"width=%ld height=%ld",
                             (long)tg_pt_w(), (long)tg_pt_h()]);
        }
    }
    // 明确保留：hostVersion(App版本)/talosVersion(SDK版本)/hostName(包名)/os/manufacturer/brand/deviceScore/videoScore/environment/pad
    return m;
}

// ---- BBASM 小程序系统信息字典改写 ----
static NSDictionary *tg_rewrite_bbasm(NSDictionary *orig) {
    if (![orig isKindOfClass:NSDictionary.class]) return orig;
    BOOL rewriteSystem = tg_feature_enabled(@"spoofBaiduTargetedSystem");
    BOOL rewriteModel = tg_feature_enabled(@"spoofBaiduTargetedModel");
    BOOL rewriteScreen = tg_screen_enabled();
    if (!rewriteSystem && !rewriteModel && !rewriteScreen) return orig;
    NSMutableDictionary *m = [orig mutableCopy];
    if (rewriteSystem) {
        tg_set_if_key(m, @"system", [NSString stringWithFormat:@"iOS %@", tg_ios_version()]);
    }
    if (rewriteModel) {
        tg_set_if_key(m, @"model", tg_bbasm_model());
    }
    if (rewriteScreen) {
        tg_set_if_key(m, @"pixelRatio", @(tg_scale_i()));
        tg_set_if_key(m, @"devicePixelRatio", @(tg_scale_i()));
        tg_set_if_key(m, @"screenWidth", @(tg_pt_w()));
        tg_set_if_key(m, @"screenHeight", @(tg_pt_h()));
        tg_set_if_key(m, @"windowWidth", @(tg_pt_w()));
        // windowHeight 只有在原值≈真机全屏点高（即它上报的是整屏）时才改成假机型整屏高；其他内容高度原样保留，避免造错值
        NSNumber *wh = m[@"windowHeight"];
        if ([wh isKindOfClass:NSNumber.class] && wh.doubleValue > 0) {
            CGFloat realFullH = [UIScreen mainScreen].bounds.size.height;
            if (fabs(wh.doubleValue - (double)realFullH) < 0.5) m[@"windowHeight"] = @(tg_pt_h());
        }
        tg_set_if_key(m, @"statusBarHeight", @(tg_status_bar()));
    }
    // 保留：version(App版本)/host/brand=iPhone/platform=ios/SDKVersion/swanNativeVersion/language/各 *Authorized/电量/方向等
    return m;
}

// 按正则在原文上一次性、从后往前做字面量替换，替换文本不再参与匹配，避免级联二次改写
static NSString *tg_replace_literal(NSString *src, NSRegularExpression *rx, NSString *repl) {
    if (!src.length || !rx) return src;
    NSArray<NSTextCheckingResult *> *matches = [rx matchesInString:src options:0 range:NSMakeRange(0, src.length)];
    if (!matches.count) return src;
    NSMutableString *ms = [src mutableCopy];
    for (NSInteger i = (NSInteger)matches.count - 1; i >= 0; i--) {
        [ms replaceCharactersInRange:matches[(NSUInteger)i].range withString:repl ?: @""];
    }
    return ms;
}

// ---- BPush 字符串安全替换：只替换硬件机型号与营销名；机型号加边界，营销名多候选单遍匹配，杜绝 SE2->SE3 级联 ----
static NSString *tg_rewrite_push(NSString *s) {
    if (![s isKindOfClass:NSString.class] || !s.length) return s;
    // Only the verified form field is changed; preserve every other byte/field.
    NSMutableArray<NSString *> *parts=[[s componentsSeparatedByString:@"&"] mutableCopy];
    NSCharacterSet *safe=[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    for(NSUInteger i=0;i<parts.count;i++) {
        NSString *part=parts[i];
        NSRange eq=[part rangeOfString:@"="];
        if(eq.location==NSNotFound) continue;
        NSString *key=[[part substringToIndex:eq.location] stringByRemovingPercentEncoding];
        if([key isEqualToString:@"device_name"]) {
            NSString *value=[tg_push_marketing() stringByAddingPercentEncodingWithAllowedCharacters:safe];
            parts[i]=[[part substringToIndex:NSMaxRange(eq)] stringByAppendingString:value ?: @""];
        }
    }
    return [parts componentsJoinedByString:@"&"];
}

// useagent_getDeviceInfo 字典分支只允许改这些承载 UA/系统/机型的键，其余字符串字段一律不碰
static NSSet<NSString *> *tg_ua_dict_keys(void) {
    static NSSet *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        set = [NSSet setWithArray:@[@"userAgent", @"ua", @"UA"]]; // 只处理 UA 形态字段；纯版本/机型值不含 UA 片段，改了也无效
    });
    return set;
}

// ---- 原始 IMP 保存 ----
static IMP tg_o_getScreenResolution = NULL;
static IMP tg_o_bp_resolution = NULL;
static IMP tg_o_talos_platform = NULL;
static IMP tg_o_talos_basic = NULL;
static IMP tg_o_bbasm_const = NULL;
static IMP tg_o_bbasm_sys = NULL;
static IMP tg_o_bdp_sysver = NULL;
static IMP tg_o_bdp_idfv = NULL;
static IMP tg_o_dm_sysver = NULL;
static IMP tg_o_ua_get = NULL;
static IMP tg_o_ua_compose = NULL;
static IMP tg_o_push_general = NULL;
static IMP tg_o_push_body = NULL;

// 安装结果计数（与“运行时命中”分开，不污染诊断 hits）
static volatile int g_tgInstalled = 0;
static volatile int g_tgBlocked = 0;

// ---- trampoline（这里的 BDS_DIAG_RECORD 才代表 App 真实读取了一次）----
// BaiduMobStatDeviceInfo +getScreenResolution -> CGSize 物理像素 {nativeW, nativeH}
static CGSize tg_getScreenResolution(id self, SEL _cmd) {
    CGSize r = tg_o_getScreenResolution
        ? ((CGSize (*)(id, SEL))tg_o_getScreenResolution)(self, _cmd) : CGSizeZero;
    if (!tg_screen_enabled()) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return r;
    }
    CGSize fake = CGSizeMake((CGFloat)tg_px_w(), (CGFloat)tg_px_h());
    BDS_DIAG_RECORD(g_diagBaiduTargeted, CGSizeEqualToSize(r, fake) ? BDSDiagStatePassed : BDSDiagStateChanged);
    return fake;
}
// UIDevice +bp_resolution -> NSString 像素 "高_宽"
static NSString *tg_bp_resolution(id self, SEL _cmd) {
    NSString *orig = tg_o_bp_resolution ? ((id (*)(id, SEL))tg_o_bp_resolution)(self, _cmd) : nil;
    if (!tg_screen_enabled()) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return orig;
    }
    NSString *fake = [NSString stringWithFormat:@"%ld_%ld", (long)tg_px_h(), (long)tg_px_w()];
    BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqualToString:fake] ? BDSDiagStatePassed : BDSDiagStateChanged);
    return fake;
}
// BDPTalosBaseInfo +platformInfo / +getBasicPlatformInfo
static id tg_talos(id self, SEL _cmd) {
    NSString *selName = NSStringFromSelector(_cmd);
    BOOL isBasic = [selName isEqualToString:@"getBasicPlatformInfo"];
    IMP o = isBasic ? tg_o_talos_basic : tg_o_talos_platform;
    id orig = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    // 诊断：每个出口用的是哪个原函数、拿到什么、改完是什么
    {
        NSDictionary *si = [orig isKindOfClass:NSDictionary.class] ? orig[@"screenInfo"] : nil;
        tg_ua_debug_set([NSString stringWithFormat:@"出口. %@", selName],
                        [NSString stringWithFormat:@"原函数=%@ 原值=%@",
                         o ? (isBasic ? @"basic" : @"platform") : @"(NULL!)",
                         [si isKindOfClass:NSDictionary.class]
                            ? [NSString stringWithFormat:@"%@x%@ scale=%@ bar=%@",
                               si[@"width"], si[@"height"], si[@"scale"], si[@"statusBarHeight"]]
                            : @"(无 screenInfo)"]);
    }
    id out = tg_rewrite_talos(orig);
    {
        NSDictionary *si = [out isKindOfClass:NSDictionary.class] ? out[@"screenInfo"] : nil;
        tg_ua_debug_set([NSString stringWithFormat:@"出口. %@ 改后", selName],
                        [si isKindOfClass:NSDictionary.class]
                            ? [NSString stringWithFormat:@"%@x%@ scale=%@ bar=%@",
                               si[@"width"], si[@"height"], si[@"scale"], si[@"statusBarHeight"]]
                            : @"(无 screenInfo)");
    }
    BOOL changed = !((orig == out) || [orig isEqual:out]);
    BDS_DIAG_RECORD(g_diagBaiduTargeted, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    return out;
}
// BBASMPlugin +getConstantSystemInfoDictionary
static id tg_bbasm_const(id self, SEL _cmd) {
    id orig = tg_o_bbasm_const ? ((id (*)(id, SEL))tg_o_bbasm_const)(self, _cmd) : nil;
    id out = tg_rewrite_bbasm(orig);
    BOOL changed = !((orig == out) || [orig isEqual:out]);
    BDS_DIAG_RECORD(g_diagBaiduTargeted, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    return out;
}
// BBASMPlugin +getSystemInfoWithAppID:cardID:（两对象参数）
static id tg_bbasm_sys2(id self, SEL _cmd, id a, id b) {
    id orig = tg_o_bbasm_sys ? ((id (*)(id, SEL, id, id))tg_o_bbasm_sys)(self, _cmd, a, b) : nil;
    id out = tg_rewrite_bbasm(orig);
    BOOL changed = !((orig == out) || [orig isEqual:out]);
    BDS_DIAG_RECORD(g_diagBaiduTargeted, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    return out;
}
// BDPDeviceUtility +getSystemVersion
static id tg_bdp_sysver(id self, SEL _cmd) {
    id orig = tg_o_bdp_sysver ? ((id (*)(id, SEL))tg_o_bdp_sysver)(self, _cmd) : nil;
    if (!tg_feature_enabled(@"spoofBaiduTargetedSystem")) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return orig;
    }
    id fake = tg_ios_version();
    BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqual:fake] ? BDSDiagStatePassed : BDSDiagStateChanged);
    return fake;
}
// BDPDeviceUtility +getIDFV：只在能确认原类型时替换；原方法返回 nil 时保持 nil，绝不凭空造对象
static id tg_bdp_idfv(id self, SEL _cmd) {
    id orig = tg_o_bdp_idfv ? ((id (*)(id, SEL))tg_o_bdp_idfv)(self, _cmd) : nil;
    // IDFV 只有一套：跟随“高级身份”开关和高级参数，不在定向随机中重复生成。
    if (!cfgBool(@"spoofBaiduSDK", NO) || !BDSRandomModeWasRun(g_config, @"advanced")) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return orig;
    }
    NSString *u = cfgStr(@"idfv", @"");
    if ([orig isKindOfClass:NSUUID.class]) {
        NSUUID *fu = u.length ? [[NSUUID alloc] initWithUUIDString:u] : nil;
        id out = fu ?: orig;
        BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqual:out] ? BDSDiagStatePassed : BDSDiagStateChanged);
        return out;
    }
    if ([orig isKindOfClass:NSString.class]) {
        id out = u.length ? u : orig;
        BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqual:out] ? BDSDiagStatePassed : BDSDiagStateChanged);
        return out;
    }
    BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
    return orig;   // nil 或其他未知类型：原样返回，避免调用方按 NSUUID 用时类型不符崩溃
}
// DMDeviceInfoWrapper +systemVersion（补上公共 UIDevice hook 漏掉的内部读取路径）
static id tg_dm_sysver(id self, SEL _cmd) {
    id orig = tg_o_dm_sysver ? ((id (*)(id, SEL))tg_o_dm_sysver)(self, _cmd) : nil;
    if (!tg_feature_enabled(@"spoofBaiduTargetedSystem")) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return orig;
    }
    id fake = tg_ios_version();
    BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqual:fake] ? BDSDiagStatePassed : BDSDiagStateChanged);
    return fake;
}
// BDPUserAgent -useagent_getDeviceInfo（0 参；字符串整体改，字典只改白名单键）
static id tg_ua_get(id self, SEL _cmd) {
    id o = tg_o_ua_get ? ((id (*)(id, SEL))tg_o_ua_get)(self, _cmd) : nil;
    if (!tg_ua_enabled()) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return o;
    }
    if ([o isKindOfClass:NSString.class]) {
        NSString *out = tg_rewrite_ua_device_info(o);
        BDS_DIAG_RECORD(g_diagBaiduTargeted, [o isEqualToString:out] ? BDSDiagStatePassed : BDSDiagStateChanged);
        return out;
    }
    if ([o isKindOfClass:NSDictionary.class]) {
        NSMutableDictionary *m = [o mutableCopy];
        BOOL changed = NO;
        for (NSString *k in [m.allKeys copy]) {
            id v = m[k];
            if ([tg_ua_dict_keys() containsObject:k] && [v isKindOfClass:NSString.class]) {
                NSString *nv = tg_rewrite_ua(v);
                if (![nv isEqualToString:v]) { m[k] = nv; changed = YES; }
            }
        }
        BDS_DIAG_RECORD(g_diagBaiduTargeted, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
        return changed ? m : o;
    }
    BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
    return o;
}
// BDPUserAgent -composeUserAgentParameterWithOrigin:shouldEncodeURI:（对象 + BOOL）
static id tg_ua_compose(id self, SEL _cmd, id origin, BOOL encode) {
    id o = tg_o_ua_compose ? ((id (*)(id, SEL, id, BOOL))tg_o_ua_compose)(self, _cmd, origin, encode) : nil;
    if (!tg_ua_enabled()) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return o;
    }
    if ([o isKindOfClass:NSString.class]) {
        NSString *out = tg_rewrite_ua(o);
        BDS_DIAG_RECORD(g_diagBaiduTargeted, [o isEqualToString:out] ? BDSDiagStatePassed : BDSDiagStateChanged);
        return out;
    }
    BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
    return o;
}
// BPushRequest -generalParamString / BPushBindRequest -HttpBody
static id tg_push(id self, SEL _cmd) {
    IMP o = [NSStringFromSelector(_cmd) isEqualToString:@"HttpBody"] ? tg_o_push_body : tg_o_push_general;
    id orig = o ? ((id (*)(id, SEL))o)(self, _cmd) : nil;
    if (!tg_feature_enabled(@"spoofBaiduTargetedPush")) {
        BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
        return orig;
    }
    if ([orig isKindOfClass:NSString.class]) {
        NSString *out = tg_rewrite_push(orig);
        BDS_DIAG_RECORD(g_diagBaiduTargeted, [orig isEqualToString:out] ? BDSDiagStatePassed : BDSDiagStateChanged);
        return out;
    }
    BDS_DIAG_RECORD(g_diagBaiduTargeted, BDSDiagStatePassed);
    return orig;
}

// ---- 安全安装器：先验签（结构体精确匹配整段编码），类方法走 metaclass，继承方法先落地本类，orig 已存则跳过 ----
static BOOL tg_encoding_ok(Method m, char expectRetFirst, const char *expectRetFull,
                           int expectArgc, const char *expectArgKinds) {
    if (!m) return NO;
    char rb[96] = {0};
    method_getReturnType(m, rb, sizeof(rb));
    if (expectRetFull) {
        if (strcmp(rb, expectRetFull) != 0) return NO;      // 结构体必须整段编码一致，例如 {CGSize=dd}
    } else {
        if (rb[0] != expectRetFirst) return NO;
    }
    unsigned n = method_getNumberOfArguments(m);
    if ((int)(n - 2) != expectArgc) return NO;
    for (int i = 0; i < expectArgc; i++) {
        char ab[16] = {0};
        method_getArgumentType(m, (unsigned)i + 2, ab, sizeof(ab));
        if (ab[0] != expectArgKinds[i]) return NO;
    }
    return YES;
}
static os_unfair_lock g_tgInstallLock = OS_UNFAIR_LOCK_INIT;
static void tg_install_one(NSString *clsName, SEL sel, BOOL isClass,
                           char expectRetFirst, const char *expectRetFull,
                           int argc, const char *argKinds,
                           IMP newImp, IMP *outOrig) {
    if (!outOrig || *outOrig) return;                 // 已安装/已核验，幂等
    Class cls = objc_getClass(clsName.UTF8String);
    if (!cls) return;                                 // 类尚未加载，等主队列重试
    Class hookCls = isClass ? object_getClass(cls) : cls;
    Method m = class_getInstanceMethod(hookCls, sel);
    if (!m) return;
    if (!tg_encoding_ok(m, expectRetFirst, expectRetFull, argc, argKinds)) {
        g_tgBlocked++;                                // 只记安装结果，不写进“运行时命中”计数
        *outOrig = (IMP)~(uintptr_t)0;               // 标记“已核验但不匹配”，避免反复尝试
        return;
    }
    IMP orig = method_getImplementation(m);
    class_addMethod(hookCls, sel, orig, method_getTypeEncoding(m)); // 继承方法落地本类，不改父类
    Method own = class_getInstanceMethod(hookCls, sel);
    *outOrig = method_getImplementation(own);
    method_setImplementation(own, newImp);
    g_tgInstalled++;
}

static int g_tgRetryCount = 0;
static void tg_install_all(void) {
    os_unfair_lock_lock(&g_tgInstallLock);            // 与 dyld/重试串行，check-and-set 原子化，杜绝把 newImp 当 orig
    tg_install_one(@"BaiduMobStatDeviceInfo", NSSelectorFromString(@"getScreenResolution"), YES,
                   '{', "{CGSize=dd}", 0, "", (IMP)tg_getScreenResolution, &tg_o_getScreenResolution);
    tg_install_one(@"UIDevice", NSSelectorFromString(@"bp_resolution"), YES,
                   '@', NULL, 0, "", (IMP)tg_bp_resolution, &tg_o_bp_resolution);
    tg_install_one(@"BDPTalosBaseInfo", NSSelectorFromString(@"platformInfo"), YES,
                   '@', NULL, 0, "", (IMP)tg_talos, &tg_o_talos_platform);
    tg_install_one(@"BDPTalosBaseInfo", NSSelectorFromString(@"getBasicPlatformInfo"), YES,
                   '@', NULL, 0, "", (IMP)tg_talos, &tg_o_talos_basic);
    tg_install_one(@"BBASMPlugin", NSSelectorFromString(@"getConstantSystemInfoDictionary"), YES,
                   '@', NULL, 0, "", (IMP)tg_bbasm_const, &tg_o_bbasm_const);
    tg_install_one(@"BBASMPlugin", NSSelectorFromString(@"getSystemInfoWithAppID:cardID:"), YES,
                   '@', NULL, 2, "@@", (IMP)tg_bbasm_sys2, &tg_o_bbasm_sys);
    tg_install_one(@"BDPDeviceUtility", NSSelectorFromString(@"getSystemVersion"), YES,
                   '@', NULL, 0, "", (IMP)tg_bdp_sysver, &tg_o_bdp_sysver);
    tg_install_one(@"BDPDeviceUtility", NSSelectorFromString(@"getIDFV"), YES,
                   '@', NULL, 0, "", (IMP)tg_bdp_idfv, &tg_o_bdp_idfv);
    tg_install_one(@"DMDeviceInfoWrapper", NSSelectorFromString(@"systemVersion"), YES,
                   '@', NULL, 0, "", (IMP)tg_dm_sysver, &tg_o_dm_sysver);
    tg_install_one(@"BDPUserAgent", NSSelectorFromString(@"useagent_getDeviceInfo"), NO,
                   '@', NULL, 0, "", (IMP)tg_ua_get, &tg_o_ua_get);
    tg_install_one(@"BDPUserAgent", NSSelectorFromString(@"composeUserAgentParameterWithOrigin:shouldEncodeURI:"), NO,
                   '@', NULL, 2, "@B", (IMP)tg_ua_compose, &tg_o_ua_compose);
    tg_install_one(@"BPushRequest", NSSelectorFromString(@"generalParamString"), NO,
                   '@', NULL, 0, "", (IMP)tg_push, &tg_o_push_general);
    tg_install_one(@"BPushBindRequest", NSSelectorFromString(@"HttpBody"), NO,
                   '@', NULL, 0, "", (IMP)tg_push, &tg_o_push_body);
    os_unfair_lock_unlock(&g_tgInstallLock);
}
static BOOL tg_all_resolved(void) {
    IMP *all[] = {
        &tg_o_getScreenResolution, &tg_o_bp_resolution, &tg_o_talos_platform, &tg_o_talos_basic,
        &tg_o_bbasm_const, &tg_o_bbasm_sys, &tg_o_bdp_sysver, &tg_o_bdp_idfv, &tg_o_dm_sysver,
        &tg_o_ua_get, &tg_o_ua_compose, &tg_o_push_general, &tg_o_push_body
    };
    os_unfair_lock_lock(&g_tgInstallLock);   // 与安装写入同一把锁，避免无同步读取 IMP 指针
    BOOL ok = YES;
    for (size_t i = 0; i < sizeof(all) / sizeof(all[0]); i++) {
        if (!*all[i]) { ok = NO; break; }
    }
    os_unfair_lock_unlock(&g_tgInstallLock);
    return ok;
}
// dyld 镜像回调里不直接执行 ObjC swizzle，只投递到主队列，与定时重试同一条串行队列
static volatile int g_tgDrainQueued = 0;
static void tg_add_image_cb(const struct mach_header *mh, intptr_t slide) {
    (void)mh; (void)slide;
    // dyld 会对现有镜像集中回调，合并为主队列上的一次安装，避免启动队列短时堆积
    if (__sync_lock_test_and_set(&g_tgDrainQueued, 1)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        __sync_lock_release(&g_tgDrainQueued);  // 与 test_and_set 配对的原子释放复位，杜绝普通跨线程写竞争
        tg_install_all();
    });
}
static void tg_schedule_retry(void);
static void installBaiduTargetedHooks(void) {
    tg_install_all();
    _dyld_register_func_for_add_image(tg_add_image_cb);   // 晚加载的 framework 在主队列补 hook
    if (!tg_all_resolved()) tg_schedule_retry();          // 每 0.5s 重试，最多 30 次（约 15s）
}
static void tg_schedule_retry(void) {
    if (g_tgRetryCount >= 30) return;
    g_tgRetryCount++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        tg_install_all();
        if (!tg_all_resolved()) tg_schedule_retry();
    });
}

#pragma mark - 【四、王级】Passport 登录设备建档 Hook
// 9.22-02 点登录闪退：extraQueryParams / loadLoginWithType 未验签，且 dyld 回调里
// objc_copyClassList 会在登录框架刚加载时扫完全部类。本版只改 NSURLSession 发出的
// ssologin / 短信建档 URL，SAPI 只 hook 已核实编码的机型出口。不改 UA。
// 9.22-04：query 机型不够，补 SAPI deviceInfoForLogin 的加密 di。
// 9.22-05：setDeviceInfoToCookie 调了但请求里没有 DVIF；uname 仍漏真机。

static IMP const BDSPassSkip = (IMP)(uintptr_t)~0ULL;
static BOOL bds_pass_orig_ok(IMP p) { return p && p != BDSPassSkip; }

static NSDictionary *BDSLoginDeviceDict(void) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofBaiduSDK", NO)) return nil;
    NSString *hw = cfgStr(@"hwMachine", @"");
    if (!hw.length) return nil;
    NSString *name = cfgStr(@"deviceProfileName", @"");
    if (!name.length) name = cfgStr(@"marketingModel", @"");
    if (!name.length) name = hw;
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    m[@"PhoneModel"] = hw;
    m[@"device_name"] = name;
    NSString *sv = cfgStr(@"systemVersion", @"");
    if (sv.length) m[@"SystemVersion"] = sv;
    return m;
}

static BOOL BDSPassIsHost(NSURL *u) {
    NSString *h = (u.host ?: @"").lowercaseString;
    return [h containsString:@"wappass"] || [h containsString:@"passport.baidu"] ||
           [h isEqualToString:@"pass.baidu.com"] || [h hasSuffix:@".pass.baidu.com"];
}

static BOOL BDSPassIsArchiveURL(NSURL *u) {
    if (![u isKindOfClass:NSURL.class] || !BDSPassIsHost(u)) return NO;
    NSString *p = (u.path ?: @"").lowercaseString;
    if ([p containsString:@"ssologin"]) return YES;
    if ([p containsString:@"guidetouristnormalize"]) return YES;
    if ([p containsString:@"getdpass"] || [p containsString:@"sendsms"]) return YES;
    if ([p containsString:@"smslogin"] || [p containsString:@"smswap"] ||
        [p containsString:@"sms/login"] || [p containsString:@"login/sms"]) return YES;
    NSString *abs = (u.absoluteString ?: @"").lowercaseString;
    if ([abs containsString:@"act=bind_mobile"]) return YES;
    return NO;
}

static void BDSMergeLoginDeviceInto(NSMutableDictionary *m) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (!add || !m) return;
    [add enumerateKeysAndObjectsUsingBlock:^(id k, id v, BOOL *stop) {
        if (![m[k] isKindOfClass:NSString.class] || ![((NSString *)m[k]) length])
            m[k] = v;
    }];
}

static NSDictionary *BDSMergeLoginDevice(id extra) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (!add) return extra;
    if (extra && ![extra isKindOfClass:NSDictionary.class]) return extra;
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    if ([extra isKindOfClass:NSDictionary.class]) [m addEntriesFromDictionary:(NSDictionary *)extra];
    BDSMergeLoginDeviceInto(m);
    return m;
}

static NSString *BDSRewriteSapiPlain(NSString *s);

static NSString *BDSPassEncryptedDi(void) {
    static _Thread_local int busy;
    if (busy) return nil;
    Class c = NSClassFromString(@"SAPIDeviceInfoHelper");
    if (!c) return nil;
    busy = 1;
    NSString *di = nil;
    @try {
        SEL login = NSSelectorFromString(@"deviceInfoForLogin");
        if ([c respondsToSelector:login]) {
            id v = ((id (*)(id, SEL))objc_msgSend)(c, login);
            if ([v isKindOfClass:NSString.class] && [(NSString *)v length] > 16)
                di = (NSString *)v;
        }
        if (!di) {
            SEL plainSel = NSSelectorFromString(@"plainDeviceInfoWithInterface:");
            SEL genSel = NSSelectorFromString(@"generateDeviceInfoWithPlainString:");
            if ([c respondsToSelector:plainSel] && [c respondsToSelector:genSel]) {
                id plain = ((id (*)(id, SEL, id))objc_msgSend)(c, plainSel, @"login");
                if ([plain isKindOfClass:NSString.class]) {
                    id gen = ((id (*)(id, SEL, id))objc_msgSend)(c, genSel, BDSRewriteSapiPlain(plain));
                    if ([gen isKindOfClass:NSString.class] && [(NSString *)gen length] > 16)
                        di = (NSString *)gen;
                }
            }
        }
    } @catch (__unused NSException *e) {
        di = nil;
    }
    busy = 0;
    return di;
}

static NSString *BDSPassCookieDi(void) {
    static _Thread_local int busy;
    if (busy) return BDSPassEncryptedDi();
    Class c = NSClassFromString(@"SAPIDeviceInfoHelper");
    if (c) {
        busy = 1;
        NSString *s = nil;
        @try {
            SEL sel = NSSelectorFromString(@"deviceInfoStringForCookie");
            if ([c respondsToSelector:sel]) {
                id v = ((id (*)(id, SEL))objc_msgSend)(c, sel);
                if ([v isKindOfClass:NSString.class] && [(NSString *)v length] > 8)
                    s = (NSString *)v;
            }
        } @catch (__unused NSException *e) {
            s = nil;
        }
        busy = 0;
        if (s.length) return s;
    }
    return BDSPassEncryptedDi();
}

static NSString *BDSPassSanitizeCookieValue(NSString *v) {
    if (![v isKindOfClass:NSString.class] || !v.length) return nil;
    NSMutableString *m = [v mutableCopy];
    [m replaceOccurrencesOfString:@"\r" withString:@"" options:0 range:NSMakeRange(0, m.length)];
    [m replaceOccurrencesOfString:@"\n" withString:@"" options:0 range:NSMakeRange(0, m.length)];
    [m replaceOccurrencesOfString:@";" withString:@"" options:0 range:NSMakeRange(0, m.length)];
    [m replaceOccurrencesOfString:@"," withString:@"" options:0 range:NSMakeRange(0, m.length)];
    return m.length ? m : nil;
}

static void BDSPassEnsureDVIF(void) {
    if (!cfgBool(@"enabled", NO) || !cfgBool(@"spoofBaiduSDK", NO)) return;
    NSString *raw = BDSPassCookieDi();
    NSString *value = BDSPassSanitizeCookieValue(raw);
    if (!value.length) return;
    static NSArray<NSDictionary *> *specs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        specs = @[
            @{@"domain": @"wappass.baidu.com"},
            @{@"domain": @"passport.baidu.com"},
            @{@"domain": @"pass.baidu.com"},
            @{@"domain": @".baidu.com"},
        ];
    });
    NSHTTPCookieStorage *store = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    NSMutableArray<NSHTTPCookie *> *written = [NSMutableArray array];
    for (NSDictionary *spec in specs) {
        NSHTTPCookie *c = [NSHTTPCookie cookieWithProperties:@{
            NSHTTPCookieName: @"DVIF",
            NSHTTPCookieValue: value,
            NSHTTPCookieDomain: spec[@"domain"],
            NSHTTPCookiePath: @"/",
            NSHTTPCookieSecure: @"TRUE",
        }];
        if (!c) continue;
        [store setCookie:c];
        [written addObject:c];
    }
    if (!written.count) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        WKHTTPCookieStore *wk = [WKWebsiteDataStore defaultDataStore].httpCookieStore;
        if (!wk) return;
        for (NSHTTPCookie *c in written) {
            [wk setCookie:c completionHandler:nil];
        }
    });
}

static NSURLRequest *BDSRequestByAddingDVIF(NSURLRequest *req, NSString *value) {
    if (![req isKindOfClass:NSURLRequest.class] || !value.length) return req;
    NSString *cur = [req valueForHTTPHeaderField:@"Cookie"] ?: [req valueForHTTPHeaderField:@"cookie"];
    if (cur.length && [cur rangeOfString:@"DVIF=" options:NSCaseInsensitiveSearch].location != NSNotFound)
        return req;
    NSMutableURLRequest *m = [req isKindOfClass:NSMutableURLRequest.class] ? (NSMutableURLRequest *)req : [req mutableCopy];
    if (!m) return req;
    NSString *nv = cur.length ? [cur stringByAppendingFormat:@"; DVIF=%@", value] : [NSString stringWithFormat:@"DVIF=%@", value];
    [m setValue:nv forHTTPHeaderField:@"Cookie"];
    return m;
}

static BOOL BDSFormHasDi(NSString *s) {
    if (![s isKindOfClass:NSString.class] || !s.length) return NO;
    if ([s hasPrefix:@"di="]) return YES;
    return [s containsString:@"&di="];
}

static NSURL *BDSURLByAddingLoginDevice(NSURL *u) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (!add || ![u isKindOfClass:NSURL.class] || !BDSPassIsArchiveURL(u)) return u;
    NSURLComponents *comp = [NSURLComponents componentsWithURL:u resolvingAgainstBaseURL:NO];
    if (!comp) return u;
    NSMutableArray *items = [NSMutableArray array];
    if (comp.queryItems.count) [items addObjectsFromArray:comp.queryItems];
    NSMutableSet *have = [NSMutableSet set];
    for (NSURLQueryItem *it in items) {
        if (it.name.length) [have addObject:it.name];
    }
    __block BOOL added = NO;
    [add enumerateKeysAndObjectsUsingBlock:^(NSString *k, NSString *v, BOOL *stop) {
        if (![k isKindOfClass:NSString.class] || ![v isKindOfClass:NSString.class] || !v.length) return;
        if ([have containsObject:k]) return;
        [items addObject:[NSURLQueryItem queryItemWithName:k value:v]];
        added = YES;
    }];
    if (![have containsObject:@"di"]) {
        NSString *di = BDSPassEncryptedDi();
        if (di.length) {
            [items addObject:[NSURLQueryItem queryItemWithName:@"di" value:di]];
            added = YES;
        }
    }
    if (!added) return u;
    comp.queryItems = items;
    return comp.URL ?: u;
}

static NSURLRequest *BDSRewriteArchiveRequest(NSURLRequest *req) {
    if (![req isKindOfClass:NSURLRequest.class] || !req.URL) return req;
    NSURL *nu = BDSURLByAddingLoginDevice(req.URL);
    NSString *method = (req.HTTPMethod ?: @"GET").uppercaseString;
    BOOL post = [method isEqualToString:@"POST"] || [method isEqualToString:@"PUT"];
    NSData *body = req.HTTPBody;
    BOOL wantBodyDi = post && BDSPassIsArchiveURL(nu ?: req.URL);
    if (wantBodyDi && body.length) {
        NSString *s = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
        if (BDSFormHasDi(s)) wantBodyDi = NO;
    }
    BOOL urlChanged = nu && nu != req.URL && ![nu isEqual:req.URL];
    BOOL wantDVIF = BDSPassIsArchiveURL(nu ?: req.URL);
    NSString *dvif = nil;
    if (wantDVIF) {
        BDSPassEnsureDVIF();
        dvif = BDSPassSanitizeCookieValue(BDSPassCookieDi());
        NSString *cur = [req valueForHTTPHeaderField:@"Cookie"] ?: [req valueForHTTPHeaderField:@"cookie"];
        if (cur.length && [cur rangeOfString:@"DVIF=" options:NSCaseInsensitiveSearch].location != NSNotFound)
            wantDVIF = NO;
        if (!dvif.length) wantDVIF = NO;
    }
    if (!urlChanged && !wantBodyDi && !wantDVIF) return req;
    NSMutableURLRequest *m = [req mutableCopy];
    if (!m) return req;
    if (urlChanged) m.URL = nu;
    if (wantBodyDi) {
        NSString *di = BDSPassEncryptedDi();
        if (di.length) {
            static NSCharacterSet *ok;
            static dispatch_once_t once;
            dispatch_once(&once, ^{
                NSMutableCharacterSet *cs = [[NSCharacterSet alphanumericCharacterSet] mutableCopy];
                [cs addCharactersInString:@"-._~"];
                ok = [cs copy];
            });
            NSString *enc = [di stringByAddingPercentEncodingWithAllowedCharacters:ok] ?: di;
            NSString *s = body.length ? ([[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding] ?: @"") : @"";
            NSString *ns = s.length ? [s stringByAppendingFormat:@"&di=%@", enc]
                                    : [NSString stringWithFormat:@"di=%@", enc];
            m.HTTPBody = [ns dataUsingEncoding:NSUTF8StringEncoding];
        }
    }
    if (wantDVIF) return BDSRequestByAddingDVIF(m, dvif);
    return m;
}

static NSString *BDSRewriteSapiPlain(NSString *s) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (!add || ![s isKindOfClass:NSString.class] || !s.length) return s;
    NSString *sep = @"\x01";
    if ([s rangeOfString:sep].location == NSNotFound) return s;
    NSMutableArray<NSString *> *f = [[s componentsSeparatedByString:sep] mutableCopy];
    if (f.count < 5) return s;
    NSString *hw = add[@"PhoneModel"];
    if (hw.length && f.count > 3) f[3] = hw;
    NSString *sv = add[@"SystemVersion"];
    if (sv.length && f.count > 4) f[4] = sv;
    if (f.count > 27) {
        NSString *shown = cfgStr(@"deviceModel", @"iPhone");
        if (!shown.length) shown = @"iPhone";
        f[27] = shown;
    }
    return [f componentsJoinedByString:sep];
}

static IMP bds_o_devName, bds_o_devModel, bds_o_plain, bds_o_retrieve, bds_o_generate;
static IMP bds_o_addBase, bds_o_smsWap, bds_o_smsSlim, bds_o_smsLogin;
static IMP bds_o_dt1, bds_o_dt2, bds_o_setCookie;
static os_unfair_lock g_bdsPassLock = OS_UNFAIR_LOCK_INIT;
static int g_bdsPassRetry = 0;

static NSString *bds_pass_deviceName(id self, SEL _cmd) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (add[@"device_name"]) return add[@"device_name"];
    return bds_pass_orig_ok(bds_o_devName) ? ((NSString *(*)(id, SEL))bds_o_devName)(self, _cmd) : @"iPhone";
}
static NSString *bds_pass_deviceModel(id self, SEL _cmd) {
    NSDictionary *add = BDSLoginDeviceDict();
    if (add[@"PhoneModel"]) return add[@"PhoneModel"];
    return bds_pass_orig_ok(bds_o_devModel) ? ((NSString *(*)(id, SEL))bds_o_devModel)(self, _cmd) : @"iPhone";
}
static id bds_pass_plain(id self, SEL _cmd, id iface) {
    id orig = bds_pass_orig_ok(bds_o_plain) ? ((id (*)(id, SEL, id))bds_o_plain)(self, _cmd, iface) : nil;
    if ([orig isKindOfClass:NSString.class]) return BDSRewriteSapiPlain(orig);
    if ([orig isKindOfClass:NSDictionary.class]) return BDSMergeLoginDevice(orig);
    return orig;
}
static id bds_pass_retrieve(id self, SEL _cmd, id keys) {
    id orig = bds_pass_orig_ok(bds_o_retrieve) ? ((id (*)(id, SEL, id))bds_o_retrieve)(self, _cmd, keys) : nil;
    if ([orig isKindOfClass:NSDictionary.class]) return BDSMergeLoginDevice(orig);
    return orig;
}
static id bds_pass_generate(id self, SEL _cmd, id plain) {
    id fed = [plain isKindOfClass:NSString.class] ? BDSRewriteSapiPlain(plain) : plain;
    return bds_pass_orig_ok(bds_o_generate) ? ((id (*)(id, SEL, id))bds_o_generate)(self, _cmd, fed) : fed;
}
static void bds_pass_addBase(id self, SEL _cmd, id params, id iface) {
    if ([params isKindOfClass:NSMutableDictionary.class]) {
        BDSMergeLoginDeviceInto((NSMutableDictionary *)params);
    }
    if (bds_pass_orig_ok(bds_o_addBase))
        ((void (*)(id, SEL, id, id))bds_o_addBase)(self, _cmd, params, iface);
}
typedef void (*BDSPassSmsIMP)(id, SEL, id, id, id, id, id, id, id, id);
static void bds_pass_smsWap(id self, SEL _cmd, id cc, id phone, id code, id enc, id extra,
                            id success, id verify, id failure) {
    if (!bds_pass_orig_ok(bds_o_smsWap)) return;
    id merged = (extra && ![extra isKindOfClass:NSDictionary.class]) ? extra : BDSMergeLoginDevice(extra);
    ((BDSPassSmsIMP)bds_o_smsWap)(self, _cmd, cc, phone, code, enc, merged, success, verify, failure);
}
static void bds_pass_smsSlim(id self, SEL _cmd, id cc, id phone, id code, id enc, id extra,
                             id success, id verify, id failure) {
    if (!bds_pass_orig_ok(bds_o_smsSlim)) return;
    id merged = (extra && ![extra isKindOfClass:NSDictionary.class]) ? extra : BDSMergeLoginDevice(extra);
    ((BDSPassSmsIMP)bds_o_smsSlim)(self, _cmd, cc, phone, code, enc, merged, success, verify, failure);
}
static void bds_pass_smsLogin(id self, SEL _cmd, id cc, id phone, id code, id enc, id extra,
                              id success, id verify, id failure) {
    if (!bds_pass_orig_ok(bds_o_smsLogin)) return;
    id merged = (extra && ![extra isKindOfClass:NSDictionary.class]) ? extra : BDSMergeLoginDevice(extra);
    ((BDSPassSmsIMP)bds_o_smsLogin)(self, _cmd, cc, phone, code, enc, merged, success, verify, failure);
}

// --------------------------------------------------------------------------
// 【并入自 inapp-shot-112901 / 12.10.02】屏幕网址改写（本分支现版本 12.08.02）
//
// 背景：
//   定向屏幕开着时，百度自有出口（getScreenResolution / bp_resolution 等）已经跟着
//   抽中机型走。但普通请求 URL 里的 ua / cua 仍是「宽_高_iphone_App版本」，前两个
//   数字以前一直是真机物理像素（SE2 就是 750_1334），和抽中的 13 Pro / 14 Pro 对不上。
//
// 做了什么：
//   1) bds_rewrite_screen_tokens：把字符串里的 数字_数字_iphone_ 换成
//      tg_px_w()_tg_px_h()_iphone_（抽中机型 native 像素）。App 版本尾巴不动。
//      也覆盖 cua 写成 %40750_1334_iphone_ 这种编码形式。
//   2) NSURLSession dataTaskWithRequest: / completionHandler: 走 bds_pass_dt*，
//      在登录归档改写之前先改屏幕段。
//   3) WKWebView loadRequest: 同样改。
//   4) bds_install_screen_outer：启动后再晚约 0.5 秒套一层。原因是提现探针
//      BDSWithdrawProbe 在主队列才挂钩，会包在启动时那层外面；探针先记到旧的
//      750_1334，看起来像没改成功。晚挂一层后，探针记到的就是改过的像素。
//
// 不改：
//   UIScreen 仍是真机；系统玻璃、触控、截屏尺寸不动。
//   开关仍是 spoofBaiduTargetedScreen（总一键 / 一键基础会打开）。
//   不碰 CUID、不碰机型池、不碰六级 UI。
// --------------------------------------------------------------------------
static NSString *bds_rewrite_screen_tokens(NSString *s) {
    if (!tg_screen_enabled() || ![s isKindOfClass:NSString.class] || s.length < 12) return s;
    static NSRegularExpression *rx;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        rx = [NSRegularExpression regularExpressionWithPattern:@"(^|[^0-9%]|%40)([0-9]{3,4}_[0-9]{3,4}_iphone_)"
                                                      options:0 error:nil];
    });
    if (!rx) return s;
    NSRange all = NSMakeRange(0, s.length);
    if (![rx firstMatchInString:s options:0 range:all]) return s;
    NSString *repl = [NSString stringWithFormat:@"$1%ld_%ld_iphone_", (long)tg_px_w(), (long)tg_px_h()];
    return [rx stringByReplacingMatchesInString:s options:0 range:all withTemplate:repl];
}

static NSURL *bds_url_rewrite_screen_ua(NSURL *u) {
    if (!tg_screen_enabled() || ![u isKindOfClass:NSURL.class]) return u;
    NSString *abs = u.absoluteString;
    NSString *neu = bds_rewrite_screen_tokens(abs);
    if (!neu.length || [neu isEqualToString:abs]) return u;
    return [NSURL URLWithString:neu] ?: u;
}

static NSURLRequest *bds_request_with_screen_ua(NSURLRequest *req) {
    if (![req isKindOfClass:NSURLRequest.class]) return req;
    NSURL *nu = bds_url_rewrite_screen_ua(req.URL);
    if (!nu || [nu isEqual:req.URL]) return req;
    NSMutableURLRequest *m = [req mutableCopy];
    if (!m) return req;
    m.URL = nu;
    return m;
}

static IMP bds_o_wk_load;
static void bds_wk_loadRequest(id self, SEL _cmd, NSURLRequest *req) {
    NSURLRequest *r = bds_request_with_screen_ua(req);
    if (bds_o_wk_load) ((void (*)(id, SEL, NSURLRequest *))bds_o_wk_load)(self, _cmd, r);
}

// 提现探针在主队列才挂钩，会包在启动时那层的外面，先把原来的 750_1334 记下来。
// 这里晚一点再套一层，探针记到的就是改过的像素。只用一套新函数，避免和原来的钩子套成环。
static IMP bds_o_screen_dt1, bds_o_screen_dt2, bds_o_screen_dtu, bds_o_screen_dtu2, bds_o_screen_wk;
static id bds_screen_outer_dt1(id self, SEL _cmd, NSURLRequest *req) {
    NSURLRequest *r = bds_request_with_screen_ua(req);
    if (!bds_o_screen_dt1) return nil;
    return ((id (*)(id, SEL, id))bds_o_screen_dt1)(self, _cmd, r);
}
static id bds_screen_outer_dt2(id self, SEL _cmd, NSURLRequest *req, id handler) {
    NSURLRequest *r = bds_request_with_screen_ua(req);
    if (!bds_o_screen_dt2) return nil;
    return ((id (*)(id, SEL, id, id))bds_o_screen_dt2)(self, _cmd, r, handler);
}
static id bds_screen_outer_dtu(id self, SEL _cmd, NSURL *url) {
    NSURL *nu = bds_url_rewrite_screen_ua(url);
    if (!bds_o_screen_dtu) return nil;
    return ((id (*)(id, SEL, id))bds_o_screen_dtu)(self, _cmd, nu);
}
static id bds_screen_outer_dtu2(id self, SEL _cmd, NSURL *url, id handler) {
    NSURL *nu = bds_url_rewrite_screen_ua(url);
    if (!bds_o_screen_dtu2) return nil;
    return ((id (*)(id, SEL, id, id))bds_o_screen_dtu2)(self, _cmd, nu, handler);
}
static void bds_screen_outer_wk(id self, SEL _cmd, NSURLRequest *req) {
    NSURLRequest *r = bds_request_with_screen_ua(req);
    if (bds_o_screen_wk) ((void (*)(id, SEL, NSURLRequest *))bds_o_screen_wk)(self, _cmd, r);
}
static void bds_screen_steal(Class cls, SEL sel, IMP newImp, IMP *slot) {
    if (!cls || !slot || *slot) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP cur = method_getImplementation(m);
    if (!cur || cur == newImp) return;
    *slot = cur;
    method_setImplementation(m, newImp);
}
static void bds_install_screen_outer(void) {
    if (!cfgBool(@"spoofBaiduTargetedScreen", NO)) return;
    Class sess = objc_getClass("NSURLSession");
    bds_screen_steal(sess, @selector(dataTaskWithRequest:), (IMP)bds_screen_outer_dt1, &bds_o_screen_dt1);
    bds_screen_steal(sess, @selector(dataTaskWithRequest:completionHandler:), (IMP)bds_screen_outer_dt2, &bds_o_screen_dt2);
    bds_screen_steal(sess, @selector(dataTaskWithURL:), (IMP)bds_screen_outer_dtu, &bds_o_screen_dtu);
    bds_screen_steal(sess, @selector(dataTaskWithURL:completionHandler:), (IMP)bds_screen_outer_dtu2, &bds_o_screen_dtu2);
    bds_screen_steal(objc_getClass("WKWebView"), @selector(loadRequest:), (IMP)bds_screen_outer_wk, &bds_o_screen_wk);
}

static id bds_pass_dt1(id self, SEL _cmd, NSURLRequest *req) {
    NSURLRequest *r = BDSRewriteArchiveRequest(bds_request_with_screen_ua(req));
    if (!bds_pass_orig_ok(bds_o_dt1)) return nil;
    return ((id (*)(id, SEL, id))bds_o_dt1)(self, _cmd, r);
}
static id bds_pass_dt2(id self, SEL _cmd, NSURLRequest *req, id handler) {
    NSURLRequest *r = BDSRewriteArchiveRequest(bds_request_with_screen_ua(req));
    if (!bds_pass_orig_ok(bds_o_dt2)) return nil;
    return ((id (*)(id, SEL, id, id))bds_o_dt2)(self, _cmd, r, handler);
}
static void bds_pass_setCookie(id self, SEL _cmd) {
    if (bds_pass_orig_ok(bds_o_setCookie))
        ((void (*)(id, SEL))bds_o_setCookie)(self, _cmd);
    BDSPassEnsureDVIF();
}

static void bds_pass_hook(NSString *clsName, SEL sel, BOOL isClass,
                          char expectRet, int argc, const char *argKinds,
                          IMP newImp, IMP *outOrig) {
    if (!outOrig || *outOrig) return;
    Class cls = NSClassFromString(clsName);
    if (!cls) return;
    Class hookCls = isClass ? object_getClass(cls) : cls;
    Method m = class_getInstanceMethod(hookCls, sel);
    if (!m) return;
    if (!tg_encoding_ok(m, expectRet, NULL, argc, argKinds ?: "")) {
        *outOrig = BDSPassSkip;
        return;
    }
    IMP orig = method_getImplementation(m);
    if (orig == newImp) { *outOrig = orig; return; }
    class_addMethod(hookCls, sel, orig, method_getTypeEncoding(m));
    Method own = class_getInstanceMethod(hookCls, sel);
    *outOrig = method_getImplementation(own);
    method_setImplementation(own, newImp);
}

static BOOL bds_pass_class_has_sel(Class cls, SEL sel) {
    unsigned n = 0;
    Method *list = class_copyMethodList(cls, &n);
    BOOL hit = NO;
    for (unsigned i = 0; i < n && list; i++) {
        if (method_getName(list[i]) == sel) { hit = YES; break; }
    }
    if (list) free(list);
    return hit;
}

static void bds_pass_hook_own(Class cls, SEL sel, IMP newImp, IMP *outOrig) {
    if (!cls || !outOrig || *outOrig) return;
    if (!bds_pass_class_has_sel(cls, sel)) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP orig = method_getImplementation(m);
    if (orig == newImp) { *outOrig = orig; return; }
    *outOrig = orig;
    method_setImplementation(m, newImp);
}

static void bds_pass_install_session(void) {
    Class sess = NSClassFromString(@"NSURLSession");
    if (sess) {
        bds_pass_hook_own(sess, @selector(dataTaskWithRequest:), (IMP)bds_pass_dt1, &bds_o_dt1);
        bds_pass_hook_own(sess, @selector(dataTaskWithRequest:completionHandler:),
                          (IMP)bds_pass_dt2, &bds_o_dt2);
    }
    Class conc = NSClassFromString(@"__NSCFURLSession");
    if (conc && conc != sess && !bds_o_dt1) {
        bds_pass_hook_own(conc, @selector(dataTaskWithRequest:), (IMP)bds_pass_dt1, &bds_o_dt1);
        bds_pass_hook_own(conc, @selector(dataTaskWithRequest:completionHandler:),
                          (IMP)bds_pass_dt2, &bds_o_dt2);
    }
}

static void bds_pass_install_all(void) {
    os_unfair_lock_lock(&g_bdsPassLock);
    bds_pass_hook(@"SAPIDeviceInfoHelper", NSSelectorFromString(@"deviceName"), YES,
                  '@', 0, "", (IMP)bds_pass_deviceName, &bds_o_devName);
    bds_pass_hook(@"SAPIDeviceInfoHelper", NSSelectorFromString(@"deviceModel"), YES,
                  '@', 0, "", (IMP)bds_pass_deviceModel, &bds_o_devModel);
    bds_pass_hook(@"SAPIDeviceInfoHelper", NSSelectorFromString(@"plainDeviceInfoWithInterface:"), YES,
                  '@', 1, "@", (IMP)bds_pass_plain, &bds_o_plain);
    bds_pass_hook(@"SAPIDeviceInfoHelper", NSSelectorFromString(@"retrieveDeviceInfoForKeys:"), YES,
                  '@', 1, "@", (IMP)bds_pass_retrieve, &bds_o_retrieve);
    bds_pass_hook(@"SAPIDeviceInfoHelper", NSSelectorFromString(@"generateDeviceInfoWithPlainString:"), YES,
                  '@', 1, "@", (IMP)bds_pass_generate, &bds_o_generate);
    bds_pass_hook(@"SAPILoginManager", NSSelectorFromString(@"addBaseParamsWith:interface:"), NO,
                  'v', 2, "@@", (IMP)bds_pass_addBase, &bds_o_addBase);
    bds_pass_hook(@"SAPICookieManager", NSSelectorFromString(@"setDeviceInfoToCookie"), YES,
                  'v', 0, "", (IMP)bds_pass_setCookie, &bds_o_setCookie);
    bds_pass_hook(@"SAPILoginService",
                  NSSelectorFromString(@"smsWapLoginWithCountryCode:phoneNumber:smsCode:encryptedId:extraParams:success:verify:failure:"),
                  NO, 'v', 8, "@@@@@???", (IMP)bds_pass_smsWap, &bds_o_smsWap);
    bds_pass_hook(@"SAPILoginService",
                  NSSelectorFromString(@"smsWapLoginWithCountryCodeSlim:phoneNumber:smsCode:encryptedId:extraParams:success:verify:failure:"),
                  NO, 'v', 8, "@@@@@???", (IMP)bds_pass_smsSlim, &bds_o_smsSlim);
    bds_pass_hook(@"SAPILoginService",
                  NSSelectorFromString(@"smsLoginWithCountryCode:phoneNumber:smsCode:encryptedId:extraParams:success:verify:failure:"),
                  NO, 'v', 8, "@@@@@???", (IMP)bds_pass_smsLogin, &bds_o_smsLogin);
    bds_pass_install_session();
    os_unfair_lock_unlock(&g_bdsPassLock);
}

static void bds_pass_schedule_retry(void);
static void installPassportLoginArchiveHooks(void) {
    bds_pass_install_all();
    bds_pass_schedule_retry();
}
static void bds_pass_schedule_retry(void) {
    if (g_bdsPassRetry >= 12) return;
    g_bdsPassRetry++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        bds_pass_install_all();
        if (g_bdsPassRetry < 12) bds_pass_schedule_retry();
    });
}

#pragma mark - 【三、高级】sysctlbyname / CPU / 硬件与内核对齐 Hook（fishhook，纯 C）


static int bds_my_sysctlbyname(const char *name, void *oldp, size_t *oldlenp,
                                void *newp, size_t newlen) {
    // 异常参数或写入操作直接透传
    if (!name || (oldp && !oldlenp) || newp) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStatePassed);
        return orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
    }

    if (!BDS_ATOMIC_GET(g_enabledC)) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStatePassed);
        return orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
    }

    // 原有 sysctl 字符串伪装受 spoofSysctl 控制；启动时间和 CPU 使用各自独立开关。
    const char *fakeStr = NULL;
    if (BDS_ATOMIC_GET(g_spoofSysctlC)) {
        if (strcmp(name, "hw.machine") == 0) {
            fakeStr = g_hwMachine;
        } else if (strcmp(name, "hw.model") == 0) {
            fakeStr = g_hwModel;
        } else if (strcmp(name, "kern.osversion") == 0) {
            fakeStr = g_kernOSVersion;
        } else if (strcmp(name, "kern.osrelease") == 0 && g_kernOSRelease[0]) {
            fakeStr = g_kernOSRelease;
        } else if (strcmp(name, "kern.hostname") == 0) {
            fakeStr = g_kernHostname;
        }
    }

    if (fakeStr) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStateChanged);
        size_t fakeLen = strlen(fakeStr) + 1;
        if (oldp == NULL) {
            if (oldlenp) *oldlenp = fakeLen;
            return 0;
        }
        if (*oldlenp < fakeLen) {
            *oldlenp = fakeLen;
            errno = ENOMEM;
            return -1;
        }
        memcpy(oldp, fakeStr, fakeLen);
        *oldlenp = fakeLen;
        return 0;
    }

    if (BDS_ATOMIC_GET(g_spoofMemC) && strcmp(name, "hw.memsize") == 0 && g_fakeMemBytes > 0) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStateChanged);
        size_t fakeLen = sizeof(g_fakeMemBytes);
        if (oldp == NULL) {
            if (oldlenp) *oldlenp = fakeLen;
            return 0;
        }
        if (*oldlenp < fakeLen) {
            *oldlenp = fakeLen;
            errno = ENOMEM;
            return -1;
        }
        memcpy(oldp, &g_fakeMemBytes, fakeLen);
        *oldlenp = fakeLen;
        return 0;
    }

    // kern.boottime（struct timeval，16 字节）
    if (BDS_ATOMIC_GET(g_spoofBootTimeC) && strcmp(name, "kern.boottime") == 0) {
        BDS_DIAG_RECORD(g_diagBootTime, BDSDiagStateChanged);
        size_t fakeLen = sizeof(struct timeval);
        if (oldp == NULL) {
            if (oldlenp) *oldlenp = fakeLen;
            return 0;
        }
        if (*oldlenp < fakeLen) {
            *oldlenp = fakeLen;
            errno = ENOMEM;
            return -1;
        }
        *(struct timeval *)oldp = g_fakeBootTime;
        *oldlenp = fakeLen;
        return 0;
    }

    // CPU 参数（int，4 字节）
    if (BDS_ATOMIC_GET(g_spoofCPUC)) {
        int fakeInt = 0;
        int isCPUKey = 0;
        if (strcmp(name, "hw.ncpu") == 0) {
            fakeInt = g_fakeNcpu; isCPUKey = 1;
        } else if (strcmp(name, "hw.activecpu") == 0) {
            fakeInt = g_fakeActiveCPU; isCPUKey = 1;
        } else if (strcmp(name, "hw.physicalcpu") == 0) {
            fakeInt = g_fakePhysicalCPU; isCPUKey = 1;
        } else if (strcmp(name, "hw.cpufamily") == 0 && g_fakeCPUFamily != 0) {
            BDS_DIAG_RECORD(g_diagCPU, BDSDiagStateChanged);
            size_t fakeLen = sizeof(g_fakeCPUFamily);
            if (oldp == NULL) {
                if (oldlenp) *oldlenp = fakeLen;
                return 0;
            }
            if (*oldlenp < fakeLen) {
                *oldlenp = fakeLen;
                errno = ENOMEM;
                return -1;
            }
            memcpy(oldp, &g_fakeCPUFamily, fakeLen);
            *oldlenp = fakeLen;
            return 0;
        }
        if (isCPUKey) {
            BDS_DIAG_RECORD(g_diagCPU, BDSDiagStateChanged);
            size_t fakeLen = sizeof(int);
            if (oldp == NULL) {
                if (oldlenp) *oldlenp = fakeLen;
                return 0;
            }
            if (*oldlenp < fakeLen) {
                *oldlenp = fakeLen;
                errno = ENOMEM;
                return -1;
            }
            *(int *)oldp = fakeInt;
            *oldlenp = fakeLen;
            return 0;
        }
    }

    BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStatePassed);
    return orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
}

static int (*orig_uname)(struct utsname *);

static int bds_my_uname(struct utsname *buf) {
    int r = orig_uname ? orig_uname(buf) : -1;
    if (r != 0 || !buf) return r;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofSysctlC)) return r;
    if (!g_hwMachine[0]) return r;
    size_t n = sizeof(buf->machine);
    strncpy(buf->machine, g_hwMachine, n - 1);
    buf->machine[n - 1] = '\0';
    if (g_kernOSRelease[0]) {
        size_t rn = sizeof(buf->release);
        strncpy(buf->release, g_kernOSRelease, rn - 1);
        buf->release[rn - 1] = '\0';
    }
    if (g_unameVersion[0]) {
        size_t vn = sizeof(buf->version);
        strncpy(buf->version, g_unameVersion, vn - 1);
        buf->version[vn - 1] = '\0';
    }
    return r;
}

#pragma mark - 【零、基础框架】容器 UDID 标识
// 百度自己生成的 UDID 在全机共享钥匙串里。新容器也会读到旧的。
// 每个容器把自己的一串记在 Documents/bds_container_udid.txt。
// 已经用过的容器沿用它本地已有的值；空容器才新生成。读取都返回这一串，写入不落进共享钥匙串。

static NSString *g_containerUDID = nil;
static OSStatus (*orig_SecItemCopyMatching)(CFDictionaryRef, CFTypeRef *);
static OSStatus bds_my_SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result);
static OSStatus (*orig_SecItemAdd)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*orig_SecItemUpdate)(CFDictionaryRef, CFDictionaryRef);

static BOOL bds_looks_like_udid(NSString *value) {
    if (![value isKindOfClass:NSString.class] || value.length < 16 || value.length > 80) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF-"];
    return [value rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
}

static BOOL bds_text_mentions_udid(id value) {
    if ([value isKindOfClass:NSString.class]) {
        return [(NSString *)value rangeOfString:@"udid" options:NSCaseInsensitiveSearch].location != NSNotFound;
    }
    if ([value isKindOfClass:NSArray.class]) {
        for (id item in (NSArray *)value) if (bds_text_mentions_udid(item)) return YES;
    }
    return NO;
}

static BOOL bds_dict_mentions_udid(NSDictionary *dictionary) {
    if (![dictionary isKindOfClass:NSDictionary.class]) return NO;
    for (id value in dictionary.allValues) if (bds_text_mentions_udid(value)) return YES;
    return NO;
}

static NSString *bds_udid_from_prefs_file(void) {
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/com.baidu.BaiduMobileInfo.plist"];
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:path];
    NSString *fallback = nil;
    for (id key in prefs) {
        if (![key isKindOfClass:NSString.class] || !bds_text_mentions_udid(key)) continue;
        id value = prefs[key];
        if ([value isKindOfClass:NSData.class]) {
            value = [[NSString alloc] initWithData:value encoding:NSUTF8StringEncoding];
        }
        if (!bds_looks_like_udid(value)) continue;
        if ([[(NSString *)key lowercaseString] isEqualToString:@"udid"]) return value;
        if (!fallback) fallback = value;
    }
    return fallback;
}

static BOOL bds_container_was_used(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *home = NSHomeDirectory();
    if ([fm fileExistsAtPath:[home stringByAppendingPathComponent:@"Documents/baiduboxapp"]]) return YES;
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:
        [home stringByAppendingPathComponent:@"Library/Preferences/com.baidu.BaiduMobileInfo.plist"]];
    return prefs.count > 0;
}

static NSString *bds_udid_from_real_keychain(void) {
    OSStatus (*realCopy)(CFDictionaryRef, CFTypeRef *) = orig_SecItemCopyMatching;
    if (!realCopy) realCopy = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemCopyMatching");
    if (!realCopy) realCopy = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_DEFAULT, "SecItemCopyMatching");
    if (!realCopy) return nil;
    NSArray<NSString *> *accounts = @[@"sapi_share_login_udid_account", @"baiduudidkey", @"UDID"];
    for (NSString *account in accounts) {
        NSDictionary *query = @{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrAccount: account,
            (__bridge id)kSecReturnData: @YES,
            (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne,
        };
        CFTypeRef result = NULL;
        if (realCopy((__bridge CFDictionaryRef)query, &result) != errSecSuccess || !result) continue;
        NSString *text = nil;
        CFTypeID kind = CFGetTypeID(result);
        if (kind == CFDataGetTypeID()) text = [[NSString alloc] initWithData:(__bridge NSData *)result encoding:NSUTF8StringEncoding];
        else if (kind == CFStringGetTypeID()) text = [(__bridge NSString *)result copy];
        CFRelease(result);
        if (bds_looks_like_udid(text)) return text;
    }
    return nil;
}

static NSString *bds_generate_udid(void) {
    NSMutableString *value = [NSMutableString string];
    for (int i = 0; i < 5; i++) [value appendFormat:@"%08x", arc4random()];
    return value;
}

static void bds_save_container_udid(NSString *udid) {
    if (!bds_looks_like_udid(udid)) return;
    g_containerUDID = [udid copy];
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/bds_container_udid.txt"];
    [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent
                            withIntermediateDirectories:YES attributes:nil error:nil];
    [udid writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static void bds_load_container_udid(void) {
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/bds_container_udid.txt"];
    NSString *saved = [[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil]
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (bds_looks_like_udid(saved)) g_containerUDID = saved;
}

static NSString *bds_udid_value(void) {
    if (g_containerUDID.length) return g_containerUDID;
    bds_load_container_udid();
    if (g_containerUDID.length) return g_containerUDID;
    NSString *existing = bds_udid_from_prefs_file();
    if (!bds_looks_like_udid(existing)) existing = bds_generate_udid();
    bds_save_container_udid(existing);
    return g_containerUDID ?: @"";
}

static NSString *bds_hooked_udid_string(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return bds_udid_value();
}

static BOOL bds_method_is_string_getter(Method method) {
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    char type[8] = {0};
    method_getReturnType(method, type, sizeof(type));
    return type[0] == '@';
}

static void bds_hook_exact_udid_getter(Class cls, SEL sel, BOOL classMethod) {
    if (!cls) return;
    Method *methods = NULL;
    unsigned int count = 0;
    methods = class_copyMethodList(classMethod ? object_getClass(cls) : cls, &count);
    for (unsigned int i = 0; i < count; i++) {
        if (method_getName(methods[i]) != sel || !bds_method_is_string_getter(methods[i])) continue;
        method_setImplementation(methods[i], (IMP)bds_hooked_udid_string);
    }
    free(methods);
}

static void bds_hook_udid_methods_later(void) {
    static const char *classes[] = {"BIMBaiduUDID", "BPushBaiduUDID", "BaiduMtjUDID", "BaiduUDID", "BMKLocSDKUDID"};
    static const char *getters[] = {
        "getUDID", "udidFromKeychain", "fetchUDIDFromKeyChain", "fetchUDIDFromUserDefaults",
        "generateUDID", "generateFreshUDID", "generateVerifiableUDID", "createUDID"
    };
    for (size_t c = 0; c < sizeof(classes) / sizeof(classes[0]); c++) {
        Class cls = objc_lookUpClass(classes[c]);
        if (!cls) continue;
        for (size_t g = 0; g < sizeof(getters) / sizeof(getters[0]); g++) {
            SEL sel = sel_registerName(getters[g]);
            bds_hook_exact_udid_getter(cls, sel, NO);
            bds_hook_exact_udid_getter(cls, sel, YES);
        }
        if (strcmp(classes[c], "BIMBaiduUDID") == 0) {
            bds_hook_exact_udid_getter(cls, sel_registerName("value"), YES);
        }
    }
}

static OSStatus bds_udid_copy_matching(NSDictionary *dictionary, CFTypeRef *result) {
    NSData *data = [bds_udid_value() dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
    BOOL wantData = [dictionary[(__bridge id)kSecReturnData] boolValue];
    BOOL wantAttributes = [dictionary[(__bridge id)kSecReturnAttributes] boolValue];
    if (!wantData && !wantAttributes) {
        if (result) *result = NULL;
        return errSecSuccess;
    }
    if (wantAttributes) {
        NSMutableDictionary *attributes = [NSMutableDictionary dictionary];
        if (dictionary[(__bridge id)kSecAttrAccount]) attributes[(__bridge id)kSecAttrAccount] = dictionary[(__bridge id)kSecAttrAccount];
        if (dictionary[(__bridge id)kSecAttrService]) attributes[(__bridge id)kSecAttrService] = dictionary[(__bridge id)kSecAttrService];
        if (wantData) attributes[(__bridge id)kSecValueData] = data;
        if (result) *result = CFBridgingRetain(attributes);
        return errSecSuccess;
    }
    if (result) *result = CFBridgingRetain(data);
    return errSecSuccess;
}

static OSStatus bds_my_SecItemAdd(CFDictionaryRef attributes, CFTypeRef *result) {
    NSDictionary *dictionary = (__bridge NSDictionary *)attributes;
    if (bds_dict_mentions_udid(dictionary)) {
        if (result) *result = NULL;
        return errSecSuccess;
    }
    if (!orig_SecItemAdd) orig_SecItemAdd = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemAdd");
    return orig_SecItemAdd ? orig_SecItemAdd(attributes, result) : errSecUnimplemented;
}

static OSStatus bds_my_SecItemUpdate(CFDictionaryRef query, CFDictionaryRef attributes) {
    if (bds_dict_mentions_udid((__bridge NSDictionary *)query) || bds_dict_mentions_udid((__bridge NSDictionary *)attributes)) {
        return errSecSuccess;
    }
    if (!orig_SecItemUpdate) orig_SecItemUpdate = (OSStatus (*)(CFDictionaryRef, CFDictionaryRef))dlsym(RTLD_NEXT, "SecItemUpdate");
    return orig_SecItemUpdate ? orig_SecItemUpdate(query, attributes) : errSecUnimplemented;
}

static void BDSInstallContainerUDID(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        bds_load_container_udid();
        dispatch_async(dispatch_get_main_queue(), ^{
            bds_hook_udid_methods_later();
        });
    });
}

#pragma mark - 【六、禁区】Keychain 拦截 Hook（默认关，高风险）

static BOOL bds_keychainValueContainsBaidu(id value) {
    if (![value isKindOfClass:NSString.class]) return NO;
    return [(NSString *)value rangeOfString:@"baidu"
                                    options:NSCaseInsensitiveSearch].location != NSNotFound;
}

static OSStatus bds_my_SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result) {
    // Keychain 是高级功能，不能再依赖基础总开关 enabled。
    if (!g_config || !cfgBool(@"spoofKeychain", NO) || !query) {
        BDS_DIAG_RECORD(g_diagKeychain, BDSDiagStatePassed);
        if (!orig_SecItemCopyMatching) {
            orig_SecItemCopyMatching = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemCopyMatching");
        }
        return orig_SecItemCopyMatching ? orig_SecItemCopyMatching(query, result) : errSecUnimplemented;
    }

    @autoreleasepool {
        NSDictionary *dictionary = (__bridge NSDictionary *)query;
        NSArray *keys = @[
            (__bridge id)kSecAttrAccessGroup,
            (__bridge id)kSecAttrService,
            (__bridge id)kSecAttrAccount,
            (__bridge id)kSecAttrDescription,
            (__bridge id)kSecAttrLabel,
            @"agrp"
        ];
        for (id key in keys) {
            if (bds_keychainValueContainsBaidu(dictionary[key])) {
                BDS_DIAG_RECORD(g_diagKeychain, BDSDiagStateBlocked);
                if (result) *result = NULL;
                return errSecItemNotFound;
            }
        }
    }

    BDS_DIAG_RECORD(g_diagKeychain, BDSDiagStatePassed);
    if (!orig_SecItemCopyMatching) {
        orig_SecItemCopyMatching = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemCopyMatching");
    }
    return orig_SecItemCopyMatching ? orig_SecItemCopyMatching(query, result) : errSecUnimplemented;
}

#pragma mark - 【六、禁区】自定义 User-Agent Hook（默认关，高风险）

static NSString *BDSRewriteWebOSToken(NSString *ua) {
    if (![ua isKindOfClass:NSString.class] || !ua.length) return ua;
    NSString *sv = BDSLoginDeviceDict()[@"SystemVersion"];
    if (![sv isKindOfClass:NSString.class] || !sv.length) return ua;
    NSString *token = [sv stringByReplacingOccurrencesOfString:@"." withString:@"_"];
    NSString *prefix = @"CPU iPhone OS ";
    NSRange found = [ua rangeOfString:prefix];
    if (found.location == NSNotFound) return ua;
    NSUInteger start = NSMaxRange(found);
    NSUInteger i = start;
    while (i < ua.length) {
        unichar c = [ua characterAtIndex:i];
        if ((c >= '0' && c <= '9') || c == '_') i++;
        else break;
    }
    if (i == start) return ua;
    if ([[ua substringWithRange:NSMakeRange(start, i - start)] isEqualToString:token]) return ua;
    return [ua stringByReplacingCharactersInRange:NSMakeRange(start, i - start) withString:token];
}

static IMP orig_wk_setCustomUserAgent = NULL;
static void new_wk_setCustomUserAgent(id self, SEL _cmd, NSString *ua) {
    typedef void (*SetUAIMP)(id, SEL, NSString *);
    if (orig_wk_setCustomUserAgent) {
        ((SetUAIMP)orig_wk_setCustomUserAgent)(self, _cmd, BDSRewriteWebOSToken(ua));
    }
}

static IMP orig_wk_customUserAgent = NULL;
static NSString *new_wk_customUserAgent(id self, SEL _cmd) {
    typedef NSString *(*UserAgentGetterIMP)(id, SEL);
    NSString *original = orig_wk_customUserAgent
        ? ((UserAgentGetterIMP)orig_wk_customUserAgent)(self, _cmd) : nil;
    if (!cfgBool(@"spoofUserAgent", NO)) {
        BDS_DIAG_RECORD(g_diagUserAgent, BDSDiagStatePassed);
        return original;
    }
    NSString *custom = cfgStr(@"userAgent", @"");
    if (custom.length > 0) {
        BDS_DIAG_RECORD(g_diagUserAgent, BDSDiagStateChanged);
        return custom;
    }
    BDS_DIAG_RECORD(g_diagUserAgent, BDSDiagStatePassed);
    return original;
}

static IMP orig_nsmurl_setValue = NULL;
static void new_nsmurl_setValue(id self, SEL _cmd, NSString *value, NSString *field) {
    BOOL changed = NO;
    if (field && value &&
        [field caseInsensitiveCompare:@"User-Agent"] == NSOrderedSame &&
        cfgBool(@"spoofUserAgent", NO)) {
        NSString *custom = cfgStr(@"userAgent", @"");
        if (custom.length > 0) {
            value = custom;
            changed = YES;
        }
    }
    BDS_DIAG_RECORD(g_diagUserAgent, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    typedef void (*SetValueIMP)(id, SEL, NSString *, NSString *);
    if (orig_nsmurl_setValue) ((SetValueIMP)orig_nsmurl_setValue)(self, _cmd, value, field);
}

static IMP orig_nsmurl_addValue = NULL;
static void new_nsmurl_addValue(id self, SEL _cmd, NSString *value, NSString *field) {
    BOOL changed = NO;
    if (field && value &&
        [field caseInsensitiveCompare:@"User-Agent"] == NSOrderedSame &&
        cfgBool(@"spoofUserAgent", NO)) {
        NSString *custom = cfgStr(@"userAgent", @"");
        if (custom.length > 0) {
            value = custom;
            changed = YES;
        }
    }
    BDS_DIAG_RECORD(g_diagUserAgent, changed ? BDSDiagStateChanged : BDSDiagStatePassed);
    typedef void (*AddValueIMP)(id, SEL, NSString *, NSString *);
    if (orig_nsmurl_addValue) ((AddValueIMP)orig_nsmurl_addValue)(self, _cmd, value, field);
}

#pragma mark - 【六、禁区】dyld 镜像名过滤（防越狱检测子项，默认关）

static const char *(*orig_dyld_get_image_name)(uint32_t);

static const char *bds_fake_image_names[] = {
    "/System/Library/Frameworks/Foundation.framework/Foundation",
    "/System/Library/Frameworks/UIKit.framework/UIKit",
    "/usr/lib/libobjc.A.dylib",
    "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation",
    "/usr/lib/system/libsystem_kernel.dylib",
    "/usr/lib/system/libsystem_c.dylib",
    "/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics",
    "/usr/lib/libc++.1.dylib"
};
#define BDS_FAKE_IMAGE_COUNT (sizeof(bds_fake_image_names) / sizeof(bds_fake_image_names[0]))

static int bds_c_should_hide_image(const char *name) {
    if (!name) return 0;
    static const char *needles[] = {
        "BDSpoofer", "TrollFools", "TrollStore", "dopamine", "Dopamine",
        "ellekit", "ElleKit", "libhooker", "substrate", "Substrate",
        "CydiaSubstrate", "TweakInject", "/var/jb/", "roothide", "RootHide",
        "Choicy", "A-Bypass", "Shadow", "Liberty", "UnSub",
        NULL
    };
    for (int i = 0; needles[i]; i++) {
        if (strstr(name, needles[i])) return 1;
    }
    return 0;
}

static const char *bds_my_dyld_get_image_name(uint32_t image_index) {
    const char *name = orig_dyld_get_image_name(image_index);
    if (!name) {
        BDS_DIAG_RECORD(g_diagDyld, BDSDiagStatePassed);
        return name;
    }
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_bypassJailbreakC)) {
        BDS_DIAG_RECORD(g_diagDyld, BDSDiagStatePassed);
        return name;
    }
    if (bds_c_should_hide_image(name)) {
        BDS_DIAG_RECORD(g_diagDyld, BDSDiagStateChanged);
        return bds_fake_image_names[image_index % BDS_FAKE_IMAGE_COUNT];
    }
    BDS_DIAG_RECORD(g_diagDyld, BDSDiagStatePassed);
    return name;
}

#pragma mark - 【六、禁区】C 函数级文件越狱检测 Hook（防越狱检测子项，默认关）
// arm64 iOS 上 struct stat 已使用 64 位 inode（__DARWIN_ONLY_64_BIT_INO_T=1），
// stat64/struct stat64 不公开，因此不 hook stat64。

static int (*orig_stat)(const char *, struct stat *);
static int (*orig_lstat)(const char *, struct stat *);
static int (*orig_access)(const char *, int);
static FILE *(*orig_fopen)(const char *, const char *);
static DIR *(*orig_opendir)(const char *);

static int bds_my_stat(const char *path, struct stat *buf) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_bypassJailbreakC) &&
        bds_c_is_jailbreak_path(path)) {
        BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStateBlocked);
        errno = ENOENT;
        return -1;
    }
    BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStatePassed);
    if (!orig_stat) { errno = ENOENT; return -1; }
    return orig_stat(path, buf);
}

static int bds_my_lstat(const char *path, struct stat *buf) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_bypassJailbreakC) &&
        bds_c_is_jailbreak_path(path)) {
        BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStateBlocked);
        errno = ENOENT;
        return -1;
    }
    BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStatePassed);
    if (!orig_lstat) { errno = ENOENT; return -1; }
    return orig_lstat(path, buf);
}

static int bds_my_access(const char *path, int mode) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_bypassJailbreakC) &&
        bds_c_is_jailbreak_path(path)) {
        BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStateBlocked);
        errno = ENOENT;
        return -1;
    }
    BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStatePassed);
    if (!orig_access) { errno = ENOENT; return -1; }
    return orig_access(path, mode);
}

static FILE *bds_my_fopen(const char *path, const char *mode) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_bypassJailbreakC) &&
        bds_c_is_jailbreak_path(path)) {
        BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStateBlocked);
        errno = ENOENT;
        return NULL;
    }
    BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStatePassed);
    if (!orig_fopen) { errno = ENOENT; return NULL; }
    return orig_fopen(path, mode);
}

static DIR *bds_my_opendir(const char *path) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_bypassJailbreakC) &&
        bds_c_is_jailbreak_path(path)) {
        BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStateBlocked);
        errno = ENOENT;
        return NULL;
    }
    BDS_DIAG_RECORD(g_diagCFiles, BDSDiagStatePassed);
    if (!orig_opendir) { errno = ENOENT; return NULL; }
    return orig_opendir(path);
}

#pragma mark - 【六、禁区】ObjC 层越狱检测绕过（防越狱检测子项，默认关）

static NSArray<NSString *> *bds_jailbreakSchemes(void) {
    static NSArray *schemes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        schemes = @[@"cydia", @"sileo", @"zebra", @"installer", @"filza", @"undecimus", @"activator"];
    });
    return schemes;
}

static BOOL bds_isJailbreakPath(NSString *path) {
    if (!path) return NO;
    return bds_c_is_jailbreak_path(path.UTF8String) ? YES : NO;
}

static BOOL bds_isSuspiciousBundlePath(NSString *path) {
    if (!path) return NO;
    if (bds_isJailbreakPath(path)) return YES;
    NSString *lower = path.lowercaseString;
    NSArray *needles = @[@"bdspoofer", @"trollfools", @"trollstore", @"dopamine",
                         @"ellekit", @"libhooker", @"substrate", @"tweakinject",
                         @"roothide", @"/var/jb/"];
    for (NSString *n in needles) {
        if ([lower containsString:n]) return YES;
    }
    return NO;
}

static IMP orig_fileExistsAtPath = NULL;
static BOOL new_fileExistsAtPath(id self, SEL _cmd, NSString *path) {
    if (cfgBool(@"bypassJailbreakDetect", NO) && bds_isJailbreakPath(path)) {
        BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStateBlocked);
        return NO;
    }
    BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStatePassed);
    typedef BOOL (*ExistsIMP)(id, SEL, NSString *);
    if (orig_fileExistsAtPath) return ((ExistsIMP)orig_fileExistsAtPath)(self, _cmd, path);
    return NO;
}

static IMP orig_fileExistsAtPathIsDir = NULL;
static BOOL new_fileExistsAtPathIsDir(id self, SEL _cmd, NSString *path, BOOL *isDirectory) {
    if (cfgBool(@"bypassJailbreakDetect", NO) && bds_isJailbreakPath(path)) {
        BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStateBlocked);
        if (isDirectory) *isDirectory = NO;
        return NO;
    }
    BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStatePassed);
    typedef BOOL (*ExistsDirIMP)(id, SEL, NSString *, BOOL *);
    if (orig_fileExistsAtPathIsDir) return ((ExistsDirIMP)orig_fileExistsAtPathIsDir)(self, _cmd, path, isDirectory);
    return NO;
}

#pragma mark - 【二、中级】已装 App 名单与广告/探测回答 Hook
//
// 系统用 canOpenURL 问已装 App 时，按本容器名单回答。
// 微信、支付宝固定报已安装。其余主流 App 在一键基础时抽一半多，写进配置。
// 不在这份名单里的网址仍走原来的结果。
static NSArray<NSString *> *g_installOn = nil;
static IMP orig_getInstallList = NULL;

static NSArray<NSDictionary *> *bds_install_pool(void) {
    static NSArray *pool;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pool = @[
            @{@"key": @"douyin", @"name": @"抖音", @"schemes": @[@"snssdk1128"]},
            @{@"key": @"douyinlite", @"name": @"抖音极速版", @"schemes": @[@"snssdk2329"]},
            @{@"key": @"huoshan", @"name": @"抖音火山版", @"schemes": @[@"snssdk1112", @"snssdk8663"]},
            @{@"key": @"douyinmall", @"name": @"抖音商城", @"schemes": @[@"snssdk561124"]},
            @{@"key": @"toutiao", @"name": @"今日头条", @"schemes": @[@"snssdk141"]},
            @{@"key": @"toutiaolite", @"name": @"头条极速版", @"schemes": @[@"snssdk35", @"snssdk143"]},
            @{@"key": @"xigua", @"name": @"西瓜视频", @"schemes": @[@"snssdk32"]},
            @{@"key": @"fanqie", @"name": @"番茄小说", @"schemes": @[@"snssdk1180", @"dragon1967"]},
            @{@"key": @"fanqiefm", @"name": @"番茄畅听", @"schemes": @[@"novelfm3040", @"novelfm"]},
            @{@"key": @"hongguo", @"name": @"红果短剧", @"schemes": @[@"hongguo"]},
            @{@"key": @"jianying", @"name": @"剪映", @"schemes": @[@"videocut", @"jianying"]},
            @{@"key": @"qishui", @"name": @"汽水音乐", @"schemes": @[@"awememusic", @"luna"]},
            @{@"key": @"wukong", @"name": @"悟空浏览器", @"schemes": @[@"snssdk6589"]},
            @{@"key": @"doubao", @"name": @"豆包", @"schemes": @[@"doubao"]},
            @{@"key": @"taobao", @"name": @"淘宝", @"schemes": @[@"taobao", @"tbopen"]},
            @{@"key": @"jd", @"name": @"京东", @"schemes": @[@"openjd", @"openapp.jdmobile"]},
            @{@"key": @"pdd", @"name": @"拼多多", @"schemes": @[@"pinduoduo"]},
            @{@"key": @"meituan", @"name": @"美团", @"schemes": @[@"imeituan"]},
            @{@"key": @"kuaishou", @"name": @"快手", @"schemes": @[@"kwai"]},
            @{@"key": @"xhs", @"name": @"小红书", @"schemes": @[@"xhsdiscover"]},
            @{@"key": @"bili", @"name": @"哔哩哔哩", @"schemes": @[@"bilibili"]},
            @{@"key": @"weibo", @"name": @"微博", @"schemes": @[@"sinaweibo"]},
            @{@"key": @"qq", @"name": @"QQ", @"schemes": @[@"mqq", @"mqqapi"]},
            @{@"key": @"amap", @"name": @"高德", @"schemes": @[@"iosamap"]},
            @{@"key": @"netease", @"name": @"网易云", @"schemes": @[@"orpheus", @"orpheuswidget"]},
            @{@"key": @"dingtalk", @"name": @"钉钉", @"schemes": @[@"dingtalk"]},
        ];
    });
    return pool;
}

static NSDictionary<NSString *, NSString *> *bds_install_scheme_map(void) {
    static NSDictionary *map;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *built = [NSMutableDictionary dictionary];
        for (NSDictionary *app in bds_install_pool()) {
            for (NSString *scheme in app[@"schemes"]) built[scheme] = app[@"key"];
        }
        map = [built copy];
    });
    return map;
}

static NSArray<NSString *> *BDSRandomInstallList(void) {
    NSMutableArray<NSString *> *keys = [NSMutableArray array];
    for (NSDictionary *app in bds_install_pool()) [keys addObject:app[@"key"]];
    for (NSUInteger i = keys.count; i > 1; i--) {
        [keys exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
    }
    NSUInteger lo = keys.count / 2 + 1;
    NSUInteger span = keys.count / 4;
    if (span < 1) span = 1;
    NSUInteger take = lo + arc4random_uniform((uint32_t)span);
    if (take > keys.count) take = keys.count;
    return [keys subarrayWithRange:NSMakeRange(0, take)];
}

static void bds_install_ensure(void) {
    id cur = g_config[@"installListOn"];
    if ([cur isKindOfClass:NSArray.class]) {
        g_installOn = cur;
        return;
    }
    if (g_installOn) return;
    NSArray<NSString *> *drawn = BDSRandomInstallList();
    g_installOn = drawn;
    saveConfigValues(@{@"installListOn": drawn});
}

static NSString *bds_install_summary(void) {
    bds_install_ensure();
    NSMutableArray<NSString *> *names = [NSMutableArray arrayWithObjects:@"微信", @"支付宝", nil];
    NSArray *on = g_installOn ?: @[];
    for (NSDictionary *app in bds_install_pool()) {
        if ([on containsObject:app[@"key"]]) [names addObject:app[@"name"]];
    }
    return [names componentsJoinedByString:@"、"];
}

static BOOL bds_install_probing(void) {
    return [NSThread.currentThread.threadDictionary[@"bdsInstallProbe"] integerValue] > 0;
}

static void bds_probe_enter(void) {
    NSMutableDictionary *td = NSThread.currentThread.threadDictionary;
    NSInteger n = [td[@"bdsInstallProbe"] integerValue];
    td[@"bdsInstallProbe"] = @(n + 1);
}

static void bds_probe_leave(void) {
    NSMutableDictionary *td = NSThread.currentThread.threadDictionary;
    NSInteger n = [td[@"bdsInstallProbe"] integerValue] - 1;
    if (n > 0) td[@"bdsInstallProbe"] = @(n);
    else [td removeObjectForKey:@"bdsInstallProbe"];
}

static NSString *bds_url_scheme(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if (scheme.length) return scheme;
    NSString *abs = url.absoluteString.lowercaseString;
    NSRange colon = [abs rangeOfString:@":"];
    if (colon.location != NSNotFound && colon.location > 0) return [abs substringToIndex:colon.location];
    return abs ?: @"";
}

// 1 已安装，0 未安装，-1 不在这份名单里，交给原来的判断。
static int bds_install_answer(NSString *scheme) {
    if (!scheme.length) return -1;
    if ([scheme isEqualToString:@"weixin"] || [scheme isEqualToString:@"wechat"] ||
        [scheme isEqualToString:@"alipay"] || [scheme isEqualToString:@"alipays"]) {
        return 1;
    }
    NSString *key = bds_install_scheme_map()[scheme];
    if (!key.length) return -1;
    bds_install_ensure();
    return [g_installOn containsObject:key] ? 1 : 0;
}

static id new_getInstallList(id self, SEL _cmd, id arg);
static void bds_install_hook_ad(void) {
    if (orig_getInstallList) return;
    Class ad = objc_getClass("BaiduMobAdDeviceInfo");
    if (!ad) return;
    SEL sel = @selector(getInstallList:);
    if (class_getClassMethod(ad, sel)) {
        hookClass(ad, sel, (IMP)new_getInstallList, &orig_getInstallList);
    } else if (class_getInstanceMethod(ad, sel)) {
        hookInst(ad, sel, (IMP)new_getInstallList, &orig_getInstallList);
    }
}

// 广告库可能晚于插件加载。镜像进来时再挂一次，来问才能被数到。
static volatile int g_installHookQueued = 0;
static int g_probeDone = 0;
static int g_probeHooked = 0;
static void bds_probe_hook(void);
static void bds_install_image_cb(const struct mach_header *mh, intptr_t slide) {
    (void)mh; (void)slide;
    if (orig_getInstallList && g_probeDone) return;
    if (__sync_lock_test_and_set(&g_installHookQueued, 1)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        __sync_lock_release(&g_installHookQueued);
        bds_install_hook_ad();
        bds_probe_hook();
    });
}
static int g_installRetry = 0;
static void bds_install_retry(void) {
    if ((orig_getInstallList && g_probeDone) || g_installRetry >= 30) return;
    g_installRetry++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        bds_install_hook_ad();
        bds_probe_hook();
        bds_install_retry();
    });
}

static id new_getInstallList(id self, SEL _cmd, id arg) {
    BDS_DIAG_RECORD(g_diagInstallList, BDSDiagStateChanged);
    bds_install_ensure();
    bds_probe_enter();
    id result = nil;
    @try {
        if (orig_getInstallList) result = ((id (*)(id, SEL, id))orig_getInstallList)(self, _cmd, arg);
    } @finally {
        bds_probe_leave();
    }
    return result;
}

static void bds_note_scheme_ask(NSString *scheme) {
    if ([NSThread.currentThread.threadDictionary[@"bdsSchemeAskSilent"] boolValue] || !scheme.length) return;
    if ([scheme isEqualToString:@"weixin"] || [scheme isEqualToString:@"wechat"]) {
        __atomic_fetch_add(&g_schemeAsk[26], 1, __ATOMIC_RELAXED);
        return;
    }
    if ([scheme isEqualToString:@"alipay"] || [scheme isEqualToString:@"alipays"]) {
        __atomic_fetch_add(&g_schemeAsk[27], 1, __ATOMIC_RELAXED);
        return;
    }
    NSString *key = bds_install_scheme_map()[scheme];
    if (!key.length) return;
    NSUInteger i = 0;
    for (NSDictionary *app in bds_install_pool()) {
        if (i >= 26) return;
        if ([app[@"key"] isEqualToString:key]) {
            __atomic_fetch_add(&g_schemeAsk[i], 1, __ATOMIC_RELAXED);
            return;
        }
        i++;
    }
}

static NSString *bds_scheme_ask_summary(void) {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    uint64_t weixin = __atomic_load_n(&g_schemeAsk[26], __ATOMIC_RELAXED);
    uint64_t alipay = __atomic_load_n(&g_schemeAsk[27], __ATOMIC_RELAXED);
    if (weixin) [parts addObject:[NSString stringWithFormat:@"微信 %llu", (unsigned long long)weixin]];
    if (alipay) [parts addObject:[NSString stringWithFormat:@"支付宝 %llu", (unsigned long long)alipay]];
    NSUInteger i = 0;
    for (NSDictionary *app in bds_install_pool()) {
        if (i >= 26) break;
        uint64_t n = __atomic_load_n(&g_schemeAsk[i], __ATOMIC_RELAXED);
        if (n) [parts addObject:[NSString stringWithFormat:@"%@ %llu", app[@"name"], (unsigned long long)n]];
        i++;
    }
    return parts.count ? [parts componentsJoinedByString:@"、"] : @"还没有";
}

static NSString *bds_scheme_text(id value) {
    if ([value isKindOfClass:NSURL.class]) return bds_url_scheme((NSURL *)value);
    if (![value isKindOfClass:NSString.class]) return @"";
    NSString *text = [(NSString *)value lowercaseString];
    NSURL *url = [NSURL URLWithString:text];
    NSString *scheme = url ? bds_url_scheme(url) : @"";
    return scheme.length ? scheme : text;
}

static IMP orig_canOpenURL = NULL;
static BOOL new_canOpenURL(id self, SEL _cmd, NSURL *url) {
    NSString *scheme = bds_url_scheme(url);
    bds_note_scheme_ask(scheme);
    int answer = bds_install_answer(scheme);
    if (answer >= 0) {
        BDS_DIAG_RECORD(g_diagObjCJailbreak, answer == 1 ? BDSDiagStateChanged : BDSDiagStateBlocked);
        return answer == 1;
    }
    if (cfgBool(@"bypassJailbreakDetect", NO)) {
        NSString *scheme = url.scheme.lowercaseString;
        if (scheme && [bds_jailbreakSchemes() containsObject:scheme]) {
            BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStateBlocked);
            return NO;
        }
    }
    BDS_DIAG_RECORD(g_diagObjCJailbreak, BDSDiagStatePassed);
    typedef BOOL (*CanOpenIMP)(id, SEL, NSURL *);
    if (orig_canOpenURL) return ((CanOpenIMP)orig_canOpenURL)(self, _cmd, url);
    return NO;
}

// 自检当场问一遍：原来的 canOpenURL、名单、现在挂着的函数各回什么。
// 三个都对上，并且至少有一个和原来不同，才写成功。打开自检本身不计入「系统问过」。
static NSString *bds_install_verify_text(void) {
    Method method = class_getInstanceMethod([UIApplication class], @selector(canOpenURL:));
    IMP imp = method ? method_getImplementation(method) : NULL;
    BOOL hooked = (imp == (IMP)new_canOpenURL) && orig_canOpenURL != NULL;
    if (!hooked) {
        return @"\n  系统询问核对：未成功\n  钩子没挂上，问到的还是原来的结果";
    }
    NSMutableArray<NSDictionary *> *checks = [NSMutableArray array];
    [checks addObject:@{@"name": @"微信", @"scheme": @"weixin"}];
    [checks addObject:@{@"name": @"支付宝", @"scheme": @"alipay"}];
    for (NSDictionary *app in bds_install_pool()) {
        NSArray *schemes = app[@"schemes"];
        if (![schemes isKindOfClass:NSArray.class] || !schemes.count) continue;
        [checks addObject:@{@"name": app[@"name"] ?: @"", @"scheme": schemes[0]}];
    }
    typedef BOOL (*CanOpenIMP)(id, SEL, NSURL *);
    id application = [UIApplication sharedApplication];
    SEL sel = @selector(canOpenURL:);
    NSInteger checked = 0;
    NSInteger changed = 0;
    NSInteger matchedList = 0;
    NSMutableArray<NSString *> *diffLines = [NSMutableArray array];
    NSThread.currentThread.threadDictionary[@"bdsSchemeAskSilent"] = @YES;
    @try {
        for (NSDictionary *row in checks) {
            NSString *scheme = row[@"scheme"];
            NSURL *url = [NSURL URLWithString:[scheme stringByAppendingString:@"://"]];
            if (!url || !application) continue;
            BOOL original = ((CanOpenIMP)orig_canOpenURL)(application, sel, url);
            BOOL live = ((CanOpenIMP)imp)(application, sel, url);
            int list = bds_install_answer(scheme);
            if (list < 0) continue;
            checked++;
            BOOL listYes = (list == 1);
            if (live == listYes) matchedList++;
            if (original != live) {
                changed++;
                if (diffLines.count < 8) {
                    [diffLines addObject:[NSString stringWithFormat:@"%@：原来%@，名单%@，交给极速%@",
                        row[@"name"], original ? @"已装" : @"未装",
                        listYes ? @"已装" : @"未装", live ? @"已装" : @"未装"]];
                }
            }
        }
    } @finally {
        [NSThread.currentThread.threadDictionary removeObjectForKey:@"bdsSchemeAskSilent"];
    }
    NSMutableString *text = [NSMutableString string];
    if (checked > 0 && matchedList == checked && changed > 0) {
        [text appendFormat:@"\n  系统询问核对：成功\n  钩子已挂上。对过 %ld 个，%ld 个改成了名单上的结果。",
            (long)checked, (long)changed];
    } else if (checked > 0 && matchedList == checked) {
        [text appendFormat:@"\n  系统询问核对：钩子已挂上\n  对过 %ld 个，交给极速的都等于名单，但和原来一样，这次看不出改动。",
            (long)checked];
    } else {
        [text appendFormat:@"\n  系统询问核对：未成功\n  对过 %ld 个，只有 %ld 个交给极速的等于名单。",
            (long)checked, (long)matchedList];
    }
    for (NSString *line in diffLines) {
        [text appendFormat:@"\n  %@", line];
    }
    if (changed > (NSInteger)diffLines.count) {
        [text appendFormat:@"\n  其余 %ld 个也改了，这里不逐条列。", (long)(changed - (NSInteger)diffLines.count)];
    }
    return text;
}

// 名单里的 App，系统一问就按容器名单回答。不在名单里的仍走原来的结果。
typedef struct { SEL sel; IMP orig; } BDSProbeSlot;
static BDSProbeSlot g_probeIdSlots[8];
static BDSProbeSlot g_probeVoidSlots[8];
static int g_probeIdCount = 0;
static int g_probeVoidCount = 0;
typedef id (*BDSId0IMP)(id, SEL);
typedef void (*BDSVoid0IMP)(id, SEL);

static id new_probe_id(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagProbe, BDSDiagStateChanged);
    bds_probe_enter();
    id result = nil;
    @try {
        for (int i = 0; i < g_probeIdCount; i++) {
            if (g_probeIdSlots[i].sel == _cmd && g_probeIdSlots[i].orig) {
                result = ((BDSId0IMP)g_probeIdSlots[i].orig)(self, _cmd);
                break;
            }
        }
    } @finally {
        bds_probe_leave();
    }
    return result;
}

static void new_probe_void(id self, SEL _cmd) {
    BDS_DIAG_RECORD(g_diagProbe, BDSDiagStateChanged);
    bds_probe_enter();
    @try {
        for (int i = 0; i < g_probeVoidCount; i++) {
            if (g_probeVoidSlots[i].sel == _cmd && g_probeVoidSlots[i].orig) {
                ((BDSVoid0IMP)g_probeVoidSlots[i].orig)(self, _cmd);
                break;
            }
        }
    } @finally {
        bds_probe_leave();
    }
}

static BOOL bds_own_instance_method(Class cls, SEL sel, Method *out) {
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    Class sup = class_getSuperclass(cls);
    if (sup && class_getInstanceMethod(sup, sel) == m) return NO;
    if (out) *out = m;
    return YES;
}

static IMP orig_installedFromIadex = NULL;
static BOOL new_installedFromIadex(id self, SEL _cmd, id scheme, unsigned long long list1, unsigned long long list2) {
    BDS_DIAG_RECORD(g_diagProbe, BDSDiagStateChanged);
    int answer = bds_install_answer(bds_scheme_text(scheme));
    if (answer >= 0) return answer == 1;
    typedef BOOL (*InstalledIMP)(id, SEL, id, unsigned long long, unsigned long long);
    if (orig_installedFromIadex) return ((InstalledIMP)orig_installedFromIadex)(self, _cmd, scheme, list1, list2);
    return NO;
}

static IMP orig_updateIadex = NULL;
static void new_updateIadex(id self, SEL _cmd, id scheme, BOOL installed, unsigned long long *list1, unsigned long long *list2) {
    BDS_DIAG_RECORD(g_diagProbe, BDSDiagStateChanged);
    int answer = bds_install_answer(bds_scheme_text(scheme));
    if (answer >= 0) installed = (answer == 1);
    typedef void (*UpdateIMP)(id, SEL, id, BOOL, unsigned long long *, unsigned long long *);
    if (orig_updateIadex) ((UpdateIMP)orig_updateIadex)(self, _cmd, scheme, installed, list1, list2);
}

static void bds_probe_hook_named(Class cls, NSString *name, BOOL returnsObject) {
    SEL sel = NSSelectorFromString(name);
    Method m = NULL;
    if (!bds_own_instance_method(cls, sel, &m)) return;
    if (returnsObject) {
        if (g_probeIdCount >= 8) return;
        g_probeIdSlots[g_probeIdCount].sel = sel;
        g_probeIdSlots[g_probeIdCount].orig = method_getImplementation(m);
        g_probeIdCount++;
        method_setImplementation(m, (IMP)new_probe_id);
    } else {
        if (g_probeVoidCount >= 8) return;
        g_probeVoidSlots[g_probeVoidCount].sel = sel;
        g_probeVoidSlots[g_probeVoidCount].orig = method_getImplementation(m);
        g_probeVoidCount++;
        method_setImplementation(m, (IMP)new_probe_void);
    }
    g_probeHooked = 1;
}

static void bds_probe_hook(void) {
    if (g_probeDone) return;
    Class cls = objc_getClass("BaiduMobProbeManager");
    if (!cls) return;
    g_probeDone = 1;
    bds_probe_hook_named(cls, @"getIAD", YES);
    bds_probe_hook_named(cls, @"getIADEX", YES);
    bds_probe_hook_named(cls, @"getRFIAD", YES);
    bds_probe_hook_named(cls, @"dp_rf_iad", YES);
    bds_probe_hook_named(cls, @"checkRFIAD", NO);
    bds_probe_hook_named(cls, @"loadIAD", NO);
    bds_probe_hook_named(cls, @"updateIAD", NO);
    bds_probe_hook_named(cls, @"runH_F_SniffOnce", NO);
    bds_probe_hook_named(cls, @"getDifferList", NO);
    Method own = NULL;
    SEL installedSel = @selector(installedFromIadexForScheme:iadexList1:iadexList2:);
    if (bds_own_instance_method(cls, installedSel, &own)) {
        orig_installedFromIadex = method_getImplementation(own);
        method_setImplementation(own, (IMP)new_installedFromIadex);
        g_probeHooked = 1;
    }
    SEL updateSel = @selector(updateIadexWithScheme:installed:iadexList1:iadexList2:);
    if (bds_own_instance_method(cls, updateSel, &own)) {
        orig_updateIadex = method_getImplementation(own);
        method_setImplementation(own, (IMP)new_updateIadex);
        g_probeHooked = 1;
    }
}

#pragma mark - 【六、禁区】NSBundle 遍历过滤（防越狱检测子项，默认关）

static IMP orig_allFrameworks = NULL;
static NSArray *new_allFrameworks(id self, SEL _cmd) {
    typedef NSArray *(*AllFrameworksIMP)(id, SEL);
    NSArray *orig = orig_allFrameworks ? ((AllFrameworksIMP)orig_allFrameworks)(self, _cmd) : @[];
    if (!cfgBool(@"bypassJailbreakDetect", NO)) {
        BDS_DIAG_RECORD(g_diagBundles, BDSDiagStatePassed);
        return orig;
    }
    NSMutableArray *filtered = [NSMutableArray array];
    for (NSBundle *bundle in orig) {
        if (![bundle isKindOfClass:[NSBundle class]]) { [filtered addObject:bundle]; continue; }
        if (!bds_isSuspiciousBundlePath(bundle.bundlePath)) {
            [filtered addObject:bundle];
        }
    }
    BDS_DIAG_RECORD(g_diagBundles, filtered.count == orig.count ? BDSDiagStatePassed : BDSDiagStateChanged);
    return filtered;
}

static IMP orig_allBundles = NULL;
static NSArray *new_allBundles(id self, SEL _cmd) {
    typedef NSArray *(*AllBundlesIMP)(id, SEL);
    NSArray *orig = orig_allBundles ? ((AllBundlesIMP)orig_allBundles)(self, _cmd) : @[];
    if (!cfgBool(@"bypassJailbreakDetect", NO)) {
        BDS_DIAG_RECORD(g_diagBundles, BDSDiagStatePassed);
        return orig;
    }
    NSMutableArray *filtered = [NSMutableArray array];
    for (NSBundle *bundle in orig) {
        if (![bundle isKindOfClass:[NSBundle class]]) { [filtered addObject:bundle]; continue; }
        if (!bds_isSuspiciousBundlePath(bundle.bundlePath)) {
            [filtered addObject:bundle];
        }
    }
    BDS_DIAG_RECORD(g_diagBundles, filtered.count == orig.count ? BDSDiagStatePassed : BDSDiagStateChanged);
    return filtered;
}

static IMP orig_loadedBundles = NULL;
static NSArray *new_loadedBundles(id self, SEL _cmd) {
    typedef NSArray *(*LoadedBundlesIMP)(id, SEL);
    NSArray *orig = orig_loadedBundles ? ((LoadedBundlesIMP)orig_loadedBundles)(self, _cmd) : @[];
    if (!cfgBool(@"bypassJailbreakDetect", NO)) {
        BDS_DIAG_RECORD(g_diagBundles, BDSDiagStatePassed);
        return orig;
    }
    NSMutableArray *filtered = [NSMutableArray array];
    for (NSBundle *bundle in orig) {
        if (![bundle isKindOfClass:[NSBundle class]]) { [filtered addObject:bundle]; continue; }
        if (!bds_isSuspiciousBundlePath(bundle.bundlePath)) {
            [filtered addObject:bundle];
        }
    }
    BDS_DIAG_RECORD(g_diagBundles, filtered.count == orig.count ? BDSDiagStatePassed : BDSDiagStateChanged);
    return filtered;
}

#pragma mark - 【六、禁区】App Group 共享容器隔离（默认关，高风险）

static IMP orig_containerURL = NULL;
static NSURL *new_containerURL(id self, SEL _cmd, NSString *groupIdentifier) {
    if (cfgBool(@"spoofAppGroup", NO) && groupIdentifier &&
        [groupIdentifier rangeOfString:@"baidu" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        BDS_DIAG_RECORD(g_diagAppGroup, BDSDiagStateBlocked);
        return nil;
    }
    BDS_DIAG_RECORD(g_diagAppGroup, BDSDiagStatePassed);
    typedef NSURL *(*ContainerURLIMP)(id, SEL, NSString *);
    if (orig_containerURL) return ((ContainerURLIMP)orig_containerURL)(self, _cmd, groupIdentifier);
    return nil;
}

#pragma mark - 【三、高级】剪贴板保护（后台静默读取返回空）

static BOOL bds_shouldBlockPasteboardRead(id pasteboard) {
    if (!cfgBool(@"spoofPasteboard", NO)) return NO;
    UIPasteboard *general = [UIPasteboard generalPasteboard];
    if (pasteboard != general) return NO;
    // 前台读取通常来自用户主动粘贴；只阻止 App 非活动状态下读取通用剪贴板。
    return UIApplication.sharedApplication.applicationState != UIApplicationStateActive;
}

static IMP orig_pb_string = NULL;
static NSString *new_pb_string(id self, SEL _cmd) {
    if (bds_shouldBlockPasteboardRead(self)) {
        BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStateBlocked);
        return @"";
    }
    BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStatePassed);
    typedef NSString *(*PBStringIMP)(id, SEL);
    if (orig_pb_string) return ((PBStringIMP)orig_pb_string)(self, _cmd);
    return @"";
}

static IMP orig_pb_strings = NULL;
static NSArray *new_pb_strings(id self, SEL _cmd) {
    if (bds_shouldBlockPasteboardRead(self)) {
        BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStateBlocked);
        return @[];
    }
    BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStatePassed);
    typedef NSArray *(*PBStringsIMP)(id, SEL);
    if (orig_pb_strings) return ((PBStringsIMP)orig_pb_strings)(self, _cmd);
    return @[];
}

static IMP orig_pb_URL = NULL;
static NSURL *new_pb_URL(id self, SEL _cmd) {
    if (bds_shouldBlockPasteboardRead(self)) {
        BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStateBlocked);
        return nil;
    }
    BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStatePassed);
    typedef NSURL *(*PBURLIMP)(id, SEL);
    if (orig_pb_URL) return ((PBURLIMP)orig_pb_URL)(self, _cmd);
    return nil;
}

static IMP orig_pb_items = NULL;
static NSArray *new_pb_items(id self, SEL _cmd) {
    if (bds_shouldBlockPasteboardRead(self)) {
        BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStateBlocked);
        return @[];
    }
    BDS_DIAG_RECORD(g_diagPasteboard, BDSDiagStatePassed);
    typedef NSArray *(*PBItemsIMP)(id, SEL);
    if (orig_pb_items) return ((PBItemsIMP)orig_pb_items)(self, _cmd);
    return @[];
}

#pragma mark - 【三、高级】定位保护（返回未开启定位与拒绝授权）

static IMP orig_clm_locationServicesEnabled_class = NULL;
static BOOL new_clm_locationServicesEnabled_class(id self, SEL _cmd) {
    if (cfgBool(@"spoofLocation", NO)) {
        BDS_DIAG_RECORD(g_diagLocation, BDSDiagStateChanged);
        return NO;
    }
    BDS_DIAG_RECORD(g_diagLocation, BDSDiagStatePassed);
    typedef BOOL (*CLMBoolIMP)(id, SEL);
    if (orig_clm_locationServicesEnabled_class) return ((CLMBoolIMP)orig_clm_locationServicesEnabled_class)(self, _cmd);
    return NO;
}

static IMP orig_clm_authorizationStatus_class = NULL;
static NSInteger new_clm_authorizationStatus_class(id self, SEL _cmd) {
    if (cfgBool(@"spoofLocation", NO)) {
        BDS_DIAG_RECORD(g_diagLocation, BDSDiagStateChanged);
        return kCLAuthorizationStatusDenied;
    }
    BDS_DIAG_RECORD(g_diagLocation, BDSDiagStatePassed);
    typedef NSInteger (*CLMIntIMP)(id, SEL);
    if (orig_clm_authorizationStatus_class) return ((CLMIntIMP)orig_clm_authorizationStatus_class)(self, _cmd);
    return kCLAuthorizationStatusNotDetermined;
}

static IMP orig_clm_authorizationStatus_instance = NULL;
static NSInteger new_clm_authorizationStatus_instance(id self, SEL _cmd) {
    if (cfgBool(@"spoofLocation", NO)) {
        BDS_DIAG_RECORD(g_diagLocation, BDSDiagStateChanged);
        return kCLAuthorizationStatusDenied;
    }
    BDS_DIAG_RECORD(g_diagLocation, BDSDiagStatePassed);
    typedef NSInteger (*CLMIntIMP)(id, SEL);
    if (orig_clm_authorizationStatus_instance) {
        return ((CLMIntIMP)orig_clm_authorizationStatus_instance)(self, _cmd);
    }
    return kCLAuthorizationStatusNotDetermined;
}

static IMP orig_clm_location = NULL;
static CLLocation *new_clm_location(id self, SEL _cmd) {
    if (cfgBool(@"spoofLocation", NO)) {
        BDS_DIAG_RECORD(g_diagLocation, BDSDiagStateChanged);
        return nil;
    }
    BDS_DIAG_RECORD(g_diagLocation, BDSDiagStatePassed);
    typedef CLLocation *(*CLMLocIMP)(id, SEL);
    if (orig_clm_location) return ((CLMLocIMP)orig_clm_location)(self, _cmd);
    return nil;
}

#pragma mark - 【三、高级】iCloud（Ubiquity）容器隔离

static IMP orig_ubiquityContainerURL = NULL;
static NSURL *new_ubiquityContainerURL(id self, SEL _cmd, NSString *containerID) {
    if (cfgBool(@"spoofUbiquity", NO)) {
        // 只拦截默认容器（nil）和百度相关 containerID，不影响系统其他 iCloud 功能
        BOOL shouldBlock = (containerID == nil) ||
            ([containerID rangeOfString:@"baidu" options:NSCaseInsensitiveSearch].location != NSNotFound);
        if (shouldBlock) {
            BDS_DIAG_RECORD(g_diagUbiquity, BDSDiagStateBlocked);
            return nil;
        }
    }
    BDS_DIAG_RECORD(g_diagUbiquity, BDSDiagStatePassed);
    typedef NSURL *(*UbiquityIMP)(id, SEL, NSString *);
    if (orig_ubiquityContainerURL) return ((UbiquityIMP)orig_ubiquityContainerURL)(self, _cmd, containerID);
    return nil;
}

#pragma mark - 【三、高级】通讯录与日历隐私权限保护

static IMP orig_cn_authorizationStatus = NULL;
static NSInteger new_cn_authorizationStatus(id self, SEL _cmd, NSInteger entityType) {
    if (cfgBool(@"spoofPrivacyPermissions", NO)) {
        BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStateChanged);
        return 2; // CNAuthorizationStatusDenied
    }
    BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStatePassed);
    typedef NSInteger (*CNAuthIMP)(id, SEL, NSInteger);
    if (orig_cn_authorizationStatus) return ((CNAuthIMP)orig_cn_authorizationStatus)(self, _cmd, entityType);
    return 2;
}

static IMP orig_ek_authorizationStatus = NULL;
static NSInteger new_ek_authorizationStatus(id self, SEL _cmd, NSInteger entityType) {
    if (cfgBool(@"spoofPrivacyPermissions", NO)) {
        BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStateChanged);
        return 2; // EKAuthorizationStatusDenied
    }
    BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStatePassed);
    typedef NSInteger (*EKAuthIMP)(id, SEL, NSInteger);
    if (orig_ek_authorizationStatus) return ((EKAuthIMP)orig_ek_authorizationStatus)(self, _cmd, entityType);
    return 2;
}

static IMP orig_cn_requestAccess = NULL;
static void new_cn_requestAccess(id self, SEL _cmd, NSInteger entityType, void (^completionHandler)(BOOL, NSError *)) {
    if (cfgBool(@"spoofPrivacyPermissions", NO)) {
        BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStateBlocked);
        // 异步回调，与系统原始行为一致
        if (completionHandler) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                completionHandler(NO, nil);
            });
        }
        return;
    }
    BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStatePassed);
    typedef void (*CNRequestIMP)(id, SEL, NSInteger, void (^)(BOOL, NSError *));
    if (orig_cn_requestAccess) ((CNRequestIMP)orig_cn_requestAccess)(self, _cmd, entityType, completionHandler);
}

static IMP orig_ek_requestAccess = NULL;
static void new_ek_requestAccess(id self, SEL _cmd, NSInteger entityType, void (^completionHandler)(BOOL, NSError *)) {
    if (cfgBool(@"spoofPrivacyPermissions", NO)) {
        BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStateBlocked);
        if (completionHandler) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                completionHandler(NO, nil);
            });
        }
        return;
    }
    BDS_DIAG_RECORD(g_diagPrivacy, BDSDiagStatePassed);
    typedef void (*EKRequestIMP)(id, SEL, NSInteger, void (^)(BOOL, NSError *));
    if (orig_ek_requestAccess) ((EKRequestIMP)orig_ek_requestAccess)(self, _cmd, entityType, completionHandler);
}

#pragma mark - 【六、禁区】WebKit Cookie 过滤（默认关，高风险）
// 覆盖范围说明：
// getAllCookies: — 拦截 App 主动读取 Cookie
// requestHeaderFieldsWithCookies: — 拦截 NSURLSession/NSURLRequest 生成 Cookie 头
// cookiesWithResponseHeaderFields:forURL: — 拦截响应中的 Set-Cookie 写入
// 注意：WebKit 网络进程内部的 Cookie 管理可能不完全经过上述公开 API，
// 此 Hook 不能保证 100% 阻断所有网络层 Cookie 传输。

static IMP orig_wk_getAllCookies = NULL;
static IMP orig_cookieRequestHeaders = NULL;
static IMP orig_cookieSetCookies = NULL;

static BOOL bds_shouldBlockCookie(NSHTTPCookie *cookie) {
    if (!cookie) return NO;
    NSString *domain = cookie.domain.lowercaseString ?: @"";
    // 精确匹配百度域名后缀，避免 containsString 误拦截
    BOOL isBaidu = NO;
    NSArray *baiduSuffixes = @[
        @".baidu.com", @".bdstatic.com", @".bdimg.com",
        @".hao123.com", @".nuomi.com", @".baidubcs.com",
        @".baidupcs.com", @".mbd.baidu.com"
    ];
    for (NSString *suffix in baiduSuffixes) {
        if ([domain hasSuffix:suffix] || [domain isEqualToString:[suffix substringFromIndex:1]]) {
            isBaidu = YES;
            break;
        }
    }
    if (!isBaidu) return NO;
    NSString *name = cookie.name ?: @"";
    if ([name caseInsensitiveCompare:@"BDUSS"] == NSOrderedSame ||
        [name caseInsensitiveCompare:@"STOKEN"] == NSOrderedSame) {
        return NO;
    }
    static NSSet<NSString *> *blockedNames = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        blockedNames = [NSSet setWithArray:@[
            @"BAIDUID", @"BAIDUID_BFESS", @"cuid", @"cuid_galaxy2",
            @"BAIDU_DEVICE_ID", @"device_id", @"utdid", @"UTDID",
            @"bd_deviceid", @"BD_DEVICEID", @"__yjs_duid", @"__yjsv5_",
            @"PSTM", @"BDSVRTM"
        ]];
    });
    for (NSString *blockedName in blockedNames) {
        if ([name caseInsensitiveCompare:blockedName] == NSOrderedSame ||
            [name rangeOfString:blockedName options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return YES;
        }
    }
    return NO;
}

static void new_wk_getAllCookies(id self, SEL _cmd, void (^completionHandler)(NSArray<NSHTTPCookie *> *)) {
    typedef void (*WKGetAllCookiesIMP)(id, SEL, void (^)(NSArray<NSHTTPCookie *> *));
    if (!cfgBool(@"spoofWebKitCookie", NO)) {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
        if (orig_wk_getAllCookies) {
            ((WKGetAllCookiesIMP)orig_wk_getAllCookies)(self, _cmd, completionHandler);
        } else if (completionHandler) {
            completionHandler(@[]);
        }
        return;
    }
    void (^wrappedHandler)(NSArray<NSHTTPCookie *> *) = ^(NSArray<NSHTTPCookie *> *cookies) {
        NSMutableArray<NSHTTPCookie *> *filtered = [NSMutableArray array];
        for (NSHTTPCookie *cookie in cookies) {
            if (!bds_shouldBlockCookie(cookie)) [filtered addObject:cookie];
        }
        if (filtered.count != cookies.count) {
            BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStateChanged);
        } else {
            BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
        }
        if (completionHandler) completionHandler(filtered);
    };
    if (orig_wk_getAllCookies) {
        ((WKGetAllCookiesIMP)orig_wk_getAllCookies)(self, _cmd, wrappedHandler);
    } else if (completionHandler) {
        completionHandler(@[]);
    }
}

static NSDictionary *new_cookieRequestHeaders(id self, SEL _cmd, NSArray<NSHTTPCookie *> *cookies) {
    typedef NSDictionary *(*CookieHeadersIMP)(id, SEL, NSArray *);
    if (!cfgBool(@"spoofWebKitCookie", NO)) {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
        if (orig_cookieRequestHeaders) return ((CookieHeadersIMP)orig_cookieRequestHeaders)(self, _cmd, cookies);
        return @{};
    }
    NSMutableArray<NSHTTPCookie *> *filtered = [NSMutableArray array];
    for (NSHTTPCookie *cookie in cookies) {
        if (!bds_shouldBlockCookie(cookie)) [filtered addObject:cookie];
    }
    if (filtered.count != cookies.count) {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStateChanged);
    } else {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
    }
    if (orig_cookieRequestHeaders) return ((CookieHeadersIMP)orig_cookieRequestHeaders)(self, _cmd, filtered);
    return @{};
}

static NSArray<NSHTTPCookie *> *new_cookieSetCookies(id self, SEL _cmd, NSDictionary *headerFields, NSURL *URL) {
    typedef NSArray *(*CookieSetIMP)(id, SEL, NSDictionary *, NSURL *);
    NSArray<NSHTTPCookie *> *original = orig_cookieSetCookies
        ? ((CookieSetIMP)orig_cookieSetCookies)(self, _cmd, headerFields, URL)
        : @[];
    if (!cfgBool(@"spoofWebKitCookie", NO)) {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
        return original;
    }
    NSMutableArray<NSHTTPCookie *> *filtered = [NSMutableArray array];
    for (NSHTTPCookie *cookie in original) {
        if (!bds_shouldBlockCookie(cookie)) [filtered addObject:cookie];
    }
    if (filtered.count != original.count) {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStateChanged);
    } else {
        BDS_DIAG_RECORD(g_diagWebKitCookie, BDSDiagStatePassed);
    }
    return filtered;
}

#pragma mark - 【二、中级】Wi-Fi SSID / BSSID Hook（fishhook）

static CFDictionaryRef (*orig_CNCopyCurrentNetworkInfo)(CFStringRef);
static int (*orig_getifaddrs)(struct ifaddrs **);

// 只有 en0 正在跑（连着 Wi-Fi）才报名字。只走流量时 en0 不在跑，返回空。
static int bds_en0_wifi_up(void) {
    if (!orig_getifaddrs) return 0;
    struct ifaddrs *list = NULL;
    if (orig_getifaddrs(&list) != 0 || !list) return 0;
    int up = 0;
    for (struct ifaddrs *ifa = list; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_name || strcmp(ifa->ifa_name, "en0") != 0) continue;
        if (ifa->ifa_flags & IFF_RUNNING) { up = 1; break; }
    }
    freeifaddrs(list);
    return up;
}

static CFDictionaryRef bds_my_CNCopyCurrentNetworkInfo(CFStringRef interfaceName) {
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofWiFiC)) {
        BDS_DIAG_RECORD(g_diagWiFi, BDSDiagStatePassed);
        return orig_CNCopyCurrentNetworkInfo ? orig_CNCopyCurrentNetworkInfo(interfaceName) : NULL;
    }
    if (!bds_en0_wifi_up()) {
        BDS_DIAG_RECORD(g_diagWiFi, BDSDiagStatePassed);
        return NULL;
    }
    if (g_wifiSSID[0] != '\0') {
        // 返回伪造的 SSID
        NSString *ssid = [[NSString alloc] initWithBytes:g_wifiSSID
                                                  length:strlen(g_wifiSSID)
                                                encoding:NSUTF8StringEncoding];
        if (!ssid) {
            BDS_DIAG_RECORD(g_diagWiFi, BDSDiagStateBlocked);
            return NULL;
        }
        if (!g_wifiBSSID[0]) {
            NSString *made = BDSRandomBSSIDForSSID(ssid);
            saveConfigValues(@{@"wifiBSSID": made});
        }
        NSString *bssid = g_wifiBSSID[0]
            ? [NSString stringWithUTF8String:g_wifiBSSID]
            : BDSRandomBSSIDForSSID(ssid);
        NSData *ssidData = [ssid dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *fake = @{
            (__bridge NSString *)kCNNetworkInfoKeySSID: ssid,
            (__bridge NSString *)kCNNetworkInfoKeyBSSID: bssid,
            (__bridge NSString *)kCNNetworkInfoKeySSIDData: ssidData
        };
        BDS_DIAG_RECORD(g_diagWiFi, BDSDiagStateChanged);
        return CFRetain((__bridge CFDictionaryRef)fake);
    }
    // 返回 NULL 表示无法获取 WiFi 信息（相当于没有连接 WiFi 或无权限）
    BDS_DIAG_RECORD(g_diagWiFi, BDSDiagStateBlocked);
    return NULL;
}

#pragma mark - 【二、中级】本地内网 IP Hook（getifaddrs / getsockname）

// 把秒数格式化成"X 天 Y 小时"，用于自检面板显示运行时长
static NSString *bds_format_duration(NSTimeInterval seconds) {
    if (seconds <= 0) return @"(未取到)";
    long long s = (long long)seconds;
    long long d = s / 86400;
    long long h = (s % 86400) / 3600;
    long long m = (s % 3600) / 60;
    if (d > 0) return [NSString stringWithFormat:@"%lld 天 %lld 小时", d, h];
    if (h > 0) return [NSString stringWithFormat:@"%lld 小时 %lld 分", h, m];
    return [NSString stringWithFormat:@"%lld 分", m];
}

static int (*orig_getsockname)(int, struct sockaddr *, socklen_t *);

// 极速用网卡名判断 VPN：utun / ppp / ipsec。名字就地改成 lo0，地址清掉。
// 不改成 en0，避免排在真 Wi-Fi 前面时把本地 IP 读丢。链表结构不动，freeifaddrs 仍可释放。
static int bds_is_vpn_ifname(const char *name) {
    if (!name || !name[0]) return 0;
    static const char *prefs[] = {"utun", "ppp", "ipsec", "tap", "tun", "gif", NULL};
    for (int i = 0; prefs[i]; i++) {
        if (strncmp(name, prefs[i], strlen(prefs[i])) == 0) return 1;
    }
    return 0;
}

static void bds_blank_ifa_addr(struct ifaddrs *ifa) {
    if (!ifa || !ifa->ifa_addr) return;
    sa_family_t family = ifa->ifa_addr->sa_family;
    if (family != AF_INET && family != AF_INET6) return;
    ifa->ifa_addr->sa_family = AF_UNSPEC;
    if (ifa->ifa_netmask) ifa->ifa_netmask->sa_family = AF_UNSPEC;
    if (ifa->ifa_dstaddr) ifa->ifa_dstaddr->sa_family = AF_UNSPEC;
}

static int bds_my_getifaddrs(struct ifaddrs **ifap) {
    int result = orig_getifaddrs(ifap);
    if (result != 0 || !ifap || !*ifap) {
        BDS_DIAG_RECORD(g_diagLocalIP, BDSDiagStatePassed);
        return result;
    }
    if (!BDS_ATOMIC_GET(g_enabledC)) {
        BDS_DIAG_RECORD(g_diagLocalIP, BDSDiagStatePassed);
        return result;
    }
    int hideLocal = BDS_ATOMIC_GET(g_spoofLocalIPC);
    int hideVpn = BDS_ATOMIC_GET(g_spoofProxyC);
    if (!hideLocal && !hideVpn) {
        BDS_DIAG_RECORD(g_diagLocalIP, BDSDiagStatePassed);
        return result;
    }
    // 总一键抽过内网地址：en0 的 IPv4 改成这个地址。没抽过，或是 IPv6，仍标成未指定。
    // 调用方仍可按原约定 freeifaddrs() 释放完整链表。
    int localChanged = 0;
    int vpnChanged = 0;
    for (struct ifaddrs *ifa = *ifap; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_name) continue;
        if (hideVpn && bds_is_vpn_ifname(ifa->ifa_name)) {
            memcpy(ifa->ifa_name, "lo0", 4);
            bds_blank_ifa_addr(ifa);
            vpnChanged = 1;
            continue;
        }
        if (hideLocal && ifa->ifa_addr && strcmp(ifa->ifa_name, "en0") == 0) {
            sa_family_t family = ifa->ifa_addr->sa_family;
            if (family == AF_INET && g_fakeLocalIPv4Ready) {
                struct sockaddr_in *sin = (struct sockaddr_in *)ifa->ifa_addr;
                sin->sin_addr = g_fakeLocalIPv4;
                if (ifa->ifa_netmask && ifa->ifa_netmask->sa_family == AF_INET) {
                    ((struct sockaddr_in *)ifa->ifa_netmask)->sin_addr.s_addr = htonl(0xffffff00u);
                }
                if (ifa->ifa_dstaddr && ifa->ifa_dstaddr->sa_family == AF_INET) {
                    uint32_t host = ntohl(g_fakeLocalIPv4.s_addr);
                    ((struct sockaddr_in *)ifa->ifa_dstaddr)->sin_addr.s_addr = htonl((host & 0xffffff00u) | 0xffu);
                }
                localChanged = 1;
            } else if (family == AF_INET || family == AF_INET6) {
                bds_blank_ifa_addr(ifa);
                localChanged = 1;
            }
        }
    }
    BDS_DIAG_RECORD(g_diagLocalIP, localChanged ? BDSDiagStateChanged : BDSDiagStatePassed);
    if (hideVpn) BDS_DIAG_RECORD(g_diagProxy, vpnChanged ? BDSDiagStateChanged : BDSDiagStatePassed);
    return result;
}

// UDP connect 不发包再 getsockname，是另一条读内网地址的路。只改写私网地址。
static int bds_my_getsockname(int fd, struct sockaddr *addr, socklen_t *len) {
    if (!orig_getsockname) return -1;
    int result = orig_getsockname(fd, addr, len);
    if (result != 0 || !addr || !len) return result;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofLocalIPC) || !g_fakeLocalIPv4Ready) return result;
    if (addr->sa_family != AF_INET || *len < (socklen_t)sizeof(struct sockaddr_in)) return result;
    struct sockaddr_in *sin = (struct sockaddr_in *)addr;
    uint32_t v = ntohl(sin->sin_addr.s_addr);
    unsigned a = (v >> 24) & 0xffu;
    unsigned b = (v >> 16) & 0xffu;
    if (!(a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168))) return result;
    sin->sin_addr = g_fakeLocalIPv4;
    BDS_DIAG_RECORD(g_diagLocalIP, BDSDiagStateChanged);
    return result;
}


// ---- 本地 IP：真值 / 当前值（供自检面板显示）----
// 真值：用保存下来的原函数直接问内核，绕过我们自己的钩子。
// 当前值：走正常路径，也就是百度会看到的值。
static void bds_scan_lan_ip(struct ifaddrs *list, NSString **out) {
    for (struct ifaddrs *ifa = list; ifa; ifa = ifa->ifa_next) {
        if (!ifa->ifa_name || !ifa->ifa_addr) continue;
        if (strcmp(ifa->ifa_name, "en0") != 0) continue;
        if (ifa->ifa_addr->sa_family != AF_INET) continue;
        char buf[INET_ADDRSTRLEN] = {0};
        struct sockaddr_in *sin = (struct sockaddr_in *)ifa->ifa_addr;
        if (inet_ntop(AF_INET, &sin->sin_addr, buf, sizeof(buf))) {
            *out = [NSString stringWithUTF8String:buf];
            return;
        }
    }
}
static NSString *bds_real_lan_ip(void) {
    struct ifaddrs *list = NULL;
    if (orig_getifaddrs && orig_getifaddrs(&list) == 0 && list) {
        NSString *ip = nil;
        bds_scan_lan_ip(list, &ip);
        freeifaddrs(list);
        if (ip.length) return ip;
    }
    return @"(未取到)";
}
static NSString *bds_current_lan_ip(void) {
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list) == 0 && list) {
        NSString *ip = nil;
        bds_scan_lan_ip(list, &ip);
        freeifaddrs(list);
        if (ip.length) return ip;
    }
    return @"(无地址)";
}

#pragma mark - 【二、中级】IOKit 电源接口（电池电量第二路径）
//
// 部分代码不走 UIDevice.batteryLevel，而是直接问 IOKit 要电源信息。
// 只改 UIDevice 而不改这里，会出现“两条路报不同电量”的矛盾，比不改还可疑。
//
// 只改描述字典里的容量与状态几个键，
// 其余字段（电池健康度、审查状态等）原样保留。
static IOPSDescFn orig_IOPSGetPowerSourceDescription = NULL;

static CFDictionaryRef bds_my_IOPSGetPowerSourceDescription(CFTypeRef blob, CFTypeRef ps) {
    CFDictionaryRef orig = orig_IOPSGetPowerSourceDescription
        ? orig_IOPSGetPowerSourceDescription(blob, ps) : NULL;
    if (!orig) return orig;
    if (!cfgBool(@"spoofBattery", NO)) return orig;
    BDS_DIAG_RECORD(g_diagBattery, BDSDiagStateChanged);
    if (![(__bridge id)orig isKindOfClass:NSDictionary.class]) return orig;
    // 严格遵守 CF 的 Get 规则：这个 API 返回的对象调用方不拥有。
    // 直接把 NSMutableDictionary 桥接出去会带 +1 引用，可能导致泄漏或过度释放；
    // 所以用 CFDictionaryCreateCopy 造一份新对象，再 CFAutorelease 交出去。
    NSMutableDictionary *d = [(__bridge NSDictionary *)orig mutableCopy];
    NSInteger pct = (NSInteger)lroundf(bds_battery_level() * 100.0f);
    if (pct < 1) pct = 1;
    if (pct > 100) pct = 100;
    d[@"Current Capacity"] = @(pct);
    d[@"Max Capacity"] = @100;
    d[@"Is Charging"] = @NO;
    d[@"Is Charged"] = @NO;
    d[@"External Connected"] = @NO;
    d[@"Power Source State"] = @"Battery Power";
    d[@"Time to Empty"] = @(pct * 6 * 60);
    [d removeObjectForKey:@"Time to Full Charge"];
    // Get 规则返回的是调用方不拥有的引用。CFAutorelease 让它活到当前自动释放池结束。
    CFDictionaryRef out = CFDictionaryCreateCopy(kCFAllocatorDefault, (__bridge CFDictionaryRef)d);
    if (!out) return orig;
    return CFAutorelease(out);
}

#pragma mark - 【二、中级】代理 / VPN 检测隐藏（默认常开）
static CFDictionaryRef (*orig_CFNetworkCopySystemProxySettings)(void);
static CFDictionaryRef (*orig_SCDynamicStoreCopyProxies)(SCDynamicStoreRef);

static CFDictionaryRef bds_my_CFNetworkCopySystemProxySettings(void) {
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofProxyC)) {
        BDS_DIAG_RECORD(g_diagProxy, BDSDiagStatePassed);
        return orig_CFNetworkCopySystemProxySettings();
    }
    BDS_DIAG_RECORD(g_diagProxy, BDSDiagStateChanged);
    // 返回空字典，表示没有代理
    return CFDictionaryCreate(NULL, NULL, NULL, 0,
                              &kCFTypeDictionaryKeyCallBacks,
                              &kCFTypeDictionaryValueCallBacks);
}

static CFDictionaryRef bds_my_SCDynamicStoreCopyProxies(SCDynamicStoreRef store) {
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofProxyC)) {
        BDS_DIAG_RECORD(g_diagProxy, BDSDiagStatePassed);
        return orig_SCDynamicStoreCopyProxies(store);
    }
    BDS_DIAG_RECORD(g_diagProxy, BDSDiagStateChanged);
    return CFDictionaryCreate(NULL, NULL, NULL, 0,
                              &kCFTypeDictionaryKeyCallBacks,
                              &kCFTypeDictionaryValueCallBacks);
}

// 极速 7.22 还会用 nw_path 枚举网卡，并按名字认出 utun / ppp。
// 枚举时直接跳过这些网卡；已经拿到的网卡，名字改报 en0，类型改报 Wi-Fi。
typedef void (^bds_nw_enum_block)(void *iface);
static const char *(*orig_nw_interface_get_name)(void *);
static unsigned int (*orig_nw_interface_get_type)(void *);
static void (*orig_nw_path_enumerate_interfaces)(void *, bds_nw_enum_block);

static const char *bds_my_nw_interface_get_name(void *iface) {
    const char *name = orig_nw_interface_get_name ? orig_nw_interface_get_name(iface) : NULL;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofProxyC)) return name;
    if (bds_is_vpn_ifname(name)) {
        BDS_DIAG_RECORD(g_diagProxy, BDSDiagStateChanged);
        return "en0";
    }
    return name;
}

static unsigned int bds_my_nw_interface_get_type(void *iface) {
    unsigned int kind = orig_nw_interface_get_type ? orig_nw_interface_get_type(iface) : 0;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofProxyC)) return kind;
    const char *name = orig_nw_interface_get_name ? orig_nw_interface_get_name(iface) : NULL;
    if (bds_is_vpn_ifname(name)) {
        BDS_DIAG_RECORD(g_diagProxy, BDSDiagStateChanged);
        return 1; // nw_interface_type_wifi
    }
    return kind;
}

static void bds_my_nw_path_enumerate_interfaces(void *path, bds_nw_enum_block block) {
    if (!orig_nw_path_enumerate_interfaces) return;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofProxyC) || !block) {
        orig_nw_path_enumerate_interfaces(path, block);
        return;
    }
    orig_nw_path_enumerate_interfaces(path, ^(void *iface) {
        const char *name = orig_nw_interface_get_name ? orig_nw_interface_get_name(iface) : NULL;
        if (bds_is_vpn_ifname(name)) {
            BDS_DIAG_RECORD(g_diagProxy, BDSDiagStateChanged);
            return;
        }
        block(iface);
    });
}

#pragma mark - 【三、高级】statfs / statvfs 磁盘剩余空间 Hook（C 层）

static int (*orig_statfs)(const char *, struct statfs *);
static int (*orig_statvfs)(const char *, struct statvfs *);

static int bds_my_statfs(const char *path, struct statfs *buf) {
    int result = orig_statfs(path, buf);
    if (result != 0 || !buf) {
        BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStatePassed);
        return result;
    }
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofStatfsC)) {
        BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStatePassed);
        return result;
    }
    BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStateChanged);
    long long diskSize = bds_disk_size_get();
    long long fakeFree = bds_disk_free_bytes(diskSize);
    if (buf->f_bsize > 0) {
        buf->f_blocks = (uint64_t)(diskSize / buf->f_bsize);
        buf->f_bfree = (uint64_t)(fakeFree / buf->f_bsize);
        buf->f_bavail = (uint64_t)(fakeFree / buf->f_bsize);
    }
    return result;
}

static int bds_my_statvfs(const char *path, struct statvfs *buf) {
    int result = orig_statvfs(path, buf);
    if (result != 0 || !buf) {
        BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStatePassed);
        return result;
    }
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofStatfsC)) {
        BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStatePassed);
        return result;
    }
    BDS_DIAG_RECORD(g_diagStatfs, BDSDiagStateChanged);
    unsigned long long diskSize = (unsigned long long)bds_disk_size_get();
    unsigned long long fakeFree = (unsigned long long)bds_disk_free_bytes((long long)diskSize);
    unsigned long frsize = buf->f_frsize > 0 ? buf->f_frsize : buf->f_bsize;
    if (frsize > 0) {
        buf->f_blocks = (fsblkcnt_t)(diskSize / frsize);
        buf->f_bfree = (fsblkcnt_t)(fakeFree / frsize);
        buf->f_bavail = (fsblkcnt_t)(fakeFree / frsize);
    }
    return result;
}

#pragma mark - 【三、高级】dlopen 反越狱动态库探测 Hook

static void *(*orig_dlopen)(const char *, int);
static int (*orig_dlopen_preflight)(const char *);

static BOOL bds_is_suspicious_dlopen_path(const char *path) {
    if (!path) return NO;
    static const char *badPaths[] = {
        "/var/jb", "/private/var/jb", "/bootstrap", "/Library/MobileSubstrate",
        "/usr/lib/TweakInject", "/.jailbreak", "/.cydia",
        "/jb", "/electra", "/chimera", "/odyssey",
        "/var/containers/Bundle/trollstore", "/TrollFools",
        NULL
    };
    for (int i = 0; badPaths[i]; i++) {
        const char *needle = badPaths[i];
        const char *hit = path;
        while ((hit = strstr(hit, needle)) != NULL) {
            int atComponentStart = (hit == path) || (hit > path && hit[-1] == '/');
            size_t end = (size_t)(hit - path) + strlen(needle);
            if (atComponentStart && (path[end] == '\0' || path[end] == '/')) return YES;
            hit++;
        }
    }
    return NO;
}

static void *bds_my_dlopen(const char *path, int mode) {
    if (!orig_dlopen) { errno = ENOENT; return NULL; }
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_spoofDlopenC) &&
        bds_is_suspicious_dlopen_path(path)) {
        BDS_DIAG_RECORD(g_diagDlopen, BDSDiagStateBlocked);
        // 让系统加载一个不存在的路径，自然设置 dlerror 并返回 NULL
        errno = ENOENT;
        return NULL;
    }
    BDS_DIAG_RECORD(g_diagDlopen, BDSDiagStatePassed);
    return orig_dlopen(path, mode);
}

static int bds_my_dlopen_preflight(const char *path) {
    if (BDS_ATOMIC_GET(g_enabledC) && BDS_ATOMIC_GET(g_spoofDlopenC) &&
        bds_is_suspicious_dlopen_path(path)) {
        BDS_DIAG_RECORD(g_diagDlopen, BDSDiagStateBlocked);
        // 不再借用固定哨兵路径，避免把插件标记写进 dlerror()。
        return 0;
    }
    BDS_DIAG_RECORD(g_diagDlopen, BDSDiagStatePassed);
    if (orig_dlopen_preflight) return orig_dlopen_preflight(path);
    return 0;
}

#pragma mark - 【零、基础框架】C 函数统一安装入口（fishhook，仅绑定已开项）

static CFTypeRef (*orig_MGCopyAnswer)(CFStringRef) = NULL;
static CFTypeRef (*orig_MGCopyAnswerWithError)(CFStringRef, int *) = NULL;

static CFStringRef bds_mg_override(CFStringRef key) {
    if (!key || CFGetTypeID(key) != CFStringGetTypeID()) return NULL;
    if (!BDS_ATOMIC_GET(g_enabledC) || !BDS_ATOMIC_GET(g_spoofSysctlC)) return NULL;
    const char *value = NULL;
    if (CFStringCompare(key, CFSTR("ProductType"), 0) == kCFCompareEqualTo) value = g_hwMachine;
    else if (CFStringCompare(key, CFSTR("HWModelStr"), 0) == kCFCompareEqualTo) value = g_hwModel;
    if (!value || !value[0]) return NULL;
    return CFStringCreateWithCString(NULL, value, kCFStringEncodingUTF8);
}

static CFTypeRef bds_my_MGCopyAnswer(CFStringRef key) {
    CFStringRef replaced = bds_mg_override(key);
    if (replaced) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStateChanged);
        return replaced;
    }
    if (!orig_MGCopyAnswer) return NULL;
    BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStatePassed);
    return orig_MGCopyAnswer(key);
}

static CFTypeRef bds_my_MGCopyAnswerWithError(CFStringRef key, int *error) {
    CFStringRef replaced = bds_mg_override(key);
    if (replaced) {
        BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStateChanged);
        if (error) *error = 0;
        return replaced;
    }
    if (!orig_MGCopyAnswerWithError) return NULL;
    BDS_DIAG_RECORD(g_diagSysctl, BDSDiagStatePassed);
    return orig_MGCopyAnswerWithError(key, error);
}

static void installCHooks(void) {
    // IOKit 的电源接口只有在 IOKit.framework 已加载时才存在于符号表里。
    // 显式加载一次，保证下面的 rebinding 一定能找到它（否则钩子会静默失效）。
    // 此时我们自己的 dlopen 钩子还没装好，所以这里就是系统实现。
    dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW);
    dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY);
    struct bds_rebinding rebindings[] = {
        {"sysctlbyname", (void *)bds_my_sysctlbyname, (void **)&orig_sysctlbyname},
        {"uname", (void *)bds_my_uname, (void **)&orig_uname},
        {"MGCopyAnswer", (void *)bds_my_MGCopyAnswer, (void **)&orig_MGCopyAnswer},
        {"MGCopyAnswerWithError", (void *)bds_my_MGCopyAnswerWithError, (void **)&orig_MGCopyAnswerWithError},
        {"SecItemCopyMatching", (void *)bds_my_SecItemCopyMatching, (void **)&orig_SecItemCopyMatching},
        {"_dyld_get_image_name", (void *)bds_my_dyld_get_image_name, (void **)&orig_dyld_get_image_name},
        {"stat", (void *)bds_my_stat, (void **)&orig_stat},
        {"lstat", (void *)bds_my_lstat, (void **)&orig_lstat},
        {"access", (void *)bds_my_access, (void **)&orig_access},
        {"fopen", (void *)bds_my_fopen, (void **)&orig_fopen},
        {"opendir", (void *)bds_my_opendir, (void **)&orig_opendir},
        {"CNCopyCurrentNetworkInfo", (void *)bds_my_CNCopyCurrentNetworkInfo, (void **)&orig_CNCopyCurrentNetworkInfo},
        {"getifaddrs", (void *)bds_my_getifaddrs, (void **)&orig_getifaddrs},
        {"getsockname", (void *)bds_my_getsockname, (void **)&orig_getsockname},
        {"IOPSGetPowerSourceDescription", (void *)bds_my_IOPSGetPowerSourceDescription, (void **)&orig_IOPSGetPowerSourceDescription},
        {"CFNetworkCopySystemProxySettings", (void *)bds_my_CFNetworkCopySystemProxySettings, (void **)&orig_CFNetworkCopySystemProxySettings},
        {"SCDynamicStoreCopyProxies", (void *)bds_my_SCDynamicStoreCopyProxies, (void **)&orig_SCDynamicStoreCopyProxies},
        {"nw_interface_get_name", (void *)bds_my_nw_interface_get_name, (void **)&orig_nw_interface_get_name},
        {"nw_interface_get_type", (void *)bds_my_nw_interface_get_type, (void **)&orig_nw_interface_get_type},
        {"nw_path_enumerate_interfaces", (void *)bds_my_nw_path_enumerate_interfaces, (void **)&orig_nw_path_enumerate_interfaces},
        {"statfs", (void *)bds_my_statfs, (void **)&orig_statfs},
        {"statvfs", (void *)bds_my_statvfs, (void **)&orig_statvfs},
        {"dlopen", (void *)bds_my_dlopen, (void **)&orig_dlopen},
        {"dlopen_preflight", (void *)bds_my_dlopen_preflight, (void **)&orig_dlopen_preflight},
    };
    bds_rebind_symbols(rebindings, sizeof(rebindings) / sizeof(rebindings[0]));
}

#pragma mark - 【七、辅助工具】悬浮配置入口与控制中心接口

static const void *BDSButtonKey = &BDSButtonKey;
static const CGFloat BDSButtonFullSize = 42.0;
static const CGFloat BDSButtonCollapsedWidth = 18.0;
static const CGFloat BDSButtonCollapsedVisibleWidth = 10.0;
static const NSTimeInterval BDSButtonCollapseDelay = 10.0;

@interface BDSUIController : NSObject
@property (nonatomic, assign) NSUInteger floatingButtonGeneration;
+ (instancetype)shared;
- (void)attachButton;
- (void)openPanel;
- (void)editSystemVersion;
- (void)editDeviceName;
- (void)editIdentifiers;
- (void)randomizeAllProfile;
- (void)randomizeBasicProfile;
- (void)randomizeAdvancedProfile;
- (void)randomizeTargetedProfile;
- (void)showDevicePoolPicker;
- (void)applyChosenDeviceProfile:(NSDictionary *)device;
- (void)showOptionalSwitches;
- (void)showTierDetail:(NSDictionary *)tier;
- (void)showCuidSettings;
- (void)showAssociationSettings;
- (void)closeSettingsPage;
- (void)showOptionalEditors;
- (void)showAdvancedSwitches;
- (void)showBaiduTargetedSwitches;
- (void)showAdvancedEditors;
- (void)showAntiAssociation;
- (void)showRiskTestSwitches;
- (void)editWiFiSSID;
- (void)editProcessHardware;
- (void)editLocaleCarrier;
- (void)editScreenStorage;
- (void)showSelfTest;
- (void)showPublicAPITest;
- (void)showDeviceIDProbe;
- (void)showHookDiagnostics;
- (void)copyDiagnosticText:(NSString *)text;
- (void)shareDiagnosticText:(NSString *)text;
- (void)presentMessage:(NSString *)message title:(NSString *)title;
- (void)showRestartNotice:(BOOL)saved;
- (void)scheduleButtonCollapse:(UIButton *)button;
- (void)expandButton:(UIButton *)button animated:(BOOL)animated;
- (void)collapseButton:(UIButton *)button;
@end

static UIWindow *BDSMainWindow(void) {
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window;
            if (!fallback && window.rootViewController && window.windowLevel == UIWindowLevelNormal) {
                fallback = window;
            }
        }
    }
    return fallback;
}

#pragma mark - 【七、辅助工具】悬浮球独立 Overlay Window（置顶防遮挡，触摸穿透）

// 只有命中悬浮球本身才响应，空白区域全部穿透给下层 App。
@interface BDSPassthroughView : UIView
@end
@implementation BDSPassthroughView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
}
@end

@interface BDSOverlayViewController : UIViewController
@end
@implementation BDSOverlayViewController
- (void)loadView {
    self.view = [BDSPassthroughView new];
}
@end

// 关键：window 自身在没有子视图命中时默认返回 self，会整块拦截触摸。
// 重写让“命中 window 自身/空白背景”时返回 nil，事件才会落回下层 App。
@interface BDSOverlayWindow : UIWindow
@end
@implementation BDSOverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
}
@end

static UIWindowScene *BDSActiveWindowScene(void) {
    UIWindowScene *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.activationState == UISceneActivationStateForegroundActive) return ws;
        if (!fallback && ws.activationState == UISceneActivationStateForegroundInactive) fallback = ws;
    }
    return fallback;
}

// 悬浮球专用独立 window，层级远离开屏广告/弹窗，不随 App keyWindow 切换被盖住。
static UIWindow *BDSFloatingOverlayWindow(void) {
    static UIWindow *sOverlay = nil;
    UIWindowScene *scene = BDSActiveWindowScene();
    if (!scene) return nil;
    if (sOverlay && sOverlay.windowScene != scene) {
        sOverlay.hidden = YES;
        sOverlay = nil;
    }
    if (!sOverlay) {
        sOverlay = [[BDSOverlayWindow alloc] initWithWindowScene:scene];
        sOverlay.frame = [scene.coordinateSpace bounds];
        sOverlay.backgroundColor = UIColor.clearColor;
        sOverlay.opaque = NO;
        sOverlay.windowLevel = UIWindowLevelAlert + 1000.0;
        sOverlay.rootViewController = [BDSOverlayViewController new];
        sOverlay.rootViewController.view.frame = sOverlay.bounds;
        sOverlay.rootViewController.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        sOverlay.rootViewController.view.backgroundColor = UIColor.clearColor;
        sOverlay.userInteractionEnabled = YES;
        sOverlay.hidden = NO;
    }
    // 广告/弹窗可能后建更高 window，每次挂载都把层级顶回去并显示。
    sOverlay.windowLevel = UIWindowLevelAlert + 1000.0;
    sOverlay.hidden = NO;
    return sOverlay;
}

static UIViewController *BDSTopFromRoot(UIViewController *controller) {
    while (controller) {
        if (controller.presentedViewController) {
            controller = controller.presentedViewController;
        } else if ([controller isKindOfClass:UINavigationController.class]) {
            controller = ((UINavigationController *)controller).visibleViewController;
        } else if ([controller isKindOfClass:UITabBarController.class]) {
            controller = ((UITabBarController *)controller).selectedViewController;
        } else {
            break;
        }
    }
    return controller;
}

static UIViewController *BDSTopController(void) {
    // 面板优先 present 在悬浮球 overlay 窗口内：盖在悬浮球之上，也不被广告/弹窗遮挡。
    UIWindow *overlay = BDSFloatingOverlayWindow();
    if (overlay.rootViewController) {
        UIViewController *top = BDSTopFromRoot(overlay.rootViewController);
        if (top) return top;
    }
    return BDSTopFromRoot(BDSMainWindow().rootViewController);
}

static NSString *BDSOnOff(BOOL value) {
    return value ? @"开" : @"关";
}

static NSString *BDSDiagStateText(int state) {
    switch (state) {
        case BDSDiagStatePassed: return @"透传原值";
        case BDSDiagStateChanged: return @"返回修改值";
        case BDSDiagStateBlocked: return @"已拦截";
        default: return @"未调用";
    }
}

static void BDSAppendDiagLine(NSMutableString *text, NSString *name, BDSDiagCounter *counter) {
    uint64_t hits = bds_diag_load64(&counter->hits);
    uint64_t passed = bds_diag_load64(&counter->passed);
    uint64_t changed = bds_diag_load64(&counter->changed);
    uint64_t blocked = bds_diag_load64(&counter->blocked);
    int state = bds_diag_load_state(&counter->lastState);
    [text appendFormat:@"\n%@：读取 %llu 次 / 返回原值 %llu 次 / 返回修改值 %llu 次 / 拦截 %llu 次 / 最近：%@",
        name, (unsigned long long)hits, (unsigned long long)passed,
        (unsigned long long)changed, (unsigned long long)blocked, BDSDiagStateText(state)];
}

static NSString *BDSRandomHex32(BOOL uppercase) {
    NSString *value = [[NSUUID.UUID.UUIDString
        stringByReplacingOccurrencesOfString:@"-" withString:@""] substringToIndex:32];
    return uppercase ? value.uppercaseString : value.lowercaseString;
}

static NSDictionary *BDSRandomIdentityValues(void) {
    return @{
        @"idfa": NSUUID.UUID.UUIDString.uppercaseString,
        @"idfv": NSUUID.UUID.UUIDString.uppercaseString,
        @"deviceID": NSUUID.UUID.UUIDString.uppercaseString,
        @"cuid": BDSRandomHex32(YES),
        @"utdid": BDSRandomHex32(NO),
        @"didRandomizeAdvanced": @YES
    };
}

static NSArray<NSDictionary *> *BDSDeviceProfiles(void) {
    static NSArray<NSDictionary *> *profiles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profiles = @[
            @{@"name": @"iPhone 11", @"machine": @"iPhone12,1", @"model": @"N104AP",
              @"width": @414, @"height": @896, @"nativeWidth": @828, @"nativeHeight": @1792,
              @"scale": @2, @"memory": @4096, @"disks": @[@64, @128, @256]},
            @{@"name": @"iPhone 11 Pro", @"machine": @"iPhone12,3", @"model": @"D421AP",
              @"width": @375, @"height": @812, @"nativeWidth": @1125, @"nativeHeight": @2436,
              @"scale": @3, @"memory": @4096, @"disks": @[@64, @256, @512]},
            @{@"name": @"iPhone 11 Pro Max", @"machine": @"iPhone12,5", @"model": @"D431AP",
              @"width": @414, @"height": @896, @"nativeWidth": @1242, @"nativeHeight": @2688,
              @"scale": @3, @"memory": @4096, @"disks": @[@64, @256, @512]},
            @{@"name": @"iPhone SE (2nd generation)", @"machine": @"iPhone12,8", @"model": @"D79AP",
              @"width": @375, @"height": @667, @"nativeWidth": @750, @"nativeHeight": @1334,
              @"scale": @2, @"memory": @3072, @"disks": @[@64, @128, @256]},
            @{@"name": @"iPhone 12", @"machine": @"iPhone13,2", @"model": @"D53gAP",
              @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532,
              @"scale": @3, @"memory": @4096, @"disks": @[@64, @128, @256]},
            @{@"name": @"iPhone 12 Pro", @"machine": @"iPhone13,3", @"model": @"D53pAP",
              @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532,
              @"scale": @3, @"memory": @6144, @"disks": @[@128, @256, @512]},
            @{@"name": @"iPhone 12 Pro Max", @"machine": @"iPhone13,4", @"model": @"D54pAP",
              @"width": @428, @"height": @926, @"nativeWidth": @1284, @"nativeHeight": @2778,
              @"scale": @3, @"memory": @6144, @"disks": @[@128, @256, @512]},
            @{@"name": @"iPhone 13", @"machine": @"iPhone14,5", @"model": @"D17AP",
              @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532,
              @"scale": @3, @"memory": @4096, @"disks": @[@128, @256, @512]},
            @{@"name": @"iPhone 13 Pro", @"machine": @"iPhone14,2", @"model": @"D63AP",
              @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532,
              @"scale": @3, @"memory": @6144, @"disks": @[@128, @256, @512, @1024]},
            @{@"name": @"iPhone 13 Pro Max", @"machine": @"iPhone14,3", @"model": @"D64AP",
              @"width": @428, @"height": @926, @"nativeWidth": @1284, @"nativeHeight": @2778,
              @"scale": @3, @"memory": @6144, @"disks": @[@128, @256, @512, @1024]},
            @{@"name": @"iPhone 14", @"machine": @"iPhone14,7", @"model": @"D27AP", @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 14 Pro", @"machine": @"iPhone15,2", @"model": @"D73AP", @"width": @393, @"height": @852, @"nativeWidth": @1179, @"nativeHeight": @2556, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512,@1024]},
            @{@"name": @"iPhone 14 Pro Max", @"machine": @"iPhone15,3", @"model": @"D74AP", @"width": @430, @"height": @932, @"nativeWidth": @1290, @"nativeHeight": @2796, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512,@1024]},
            @{@"name": @"iPhone 14 Plus", @"machine": @"iPhone14,8", @"model": @"D28AP", @"width": @428, @"height": @926, @"nativeWidth": @1284, @"nativeHeight": @2778, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 15", @"machine": @"iPhone15,4", @"model": @"D37AP", @"width": @393, @"height": @852, @"nativeWidth": @1179, @"nativeHeight": @2556, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 15 Plus", @"machine": @"iPhone15,5", @"model": @"D38AP", @"width": @430, @"height": @932, @"nativeWidth": @1290, @"nativeHeight": @2796, @"scale": @3, @"memory": @6144, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 15 Pro", @"machine": @"iPhone16,1", @"model": @"D83AP", @"width": @393, @"height": @852, @"nativeWidth": @1179, @"nativeHeight": @2556, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512,@1024]},
            @{@"name": @"iPhone 15 Pro Max", @"machine": @"iPhone16,2", @"model": @"D84AP", @"width": @430, @"height": @932, @"nativeWidth": @1290, @"nativeHeight": @2796, @"scale": @3, @"memory": @8192, @"disks": @[@256,@512,@1024]},
            @{@"name": @"iPhone 16", @"machine": @"iPhone17,3", @"model": @"D47AP", @"width": @393, @"height": @852, @"nativeWidth": @1179, @"nativeHeight": @2556, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 16 Plus", @"machine": @"iPhone17,4", @"model": @"D48AP", @"width": @430, @"height": @932, @"nativeWidth": @1290, @"nativeHeight": @2796, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 16 Pro", @"machine": @"iPhone17,1", @"model": @"D93AP", @"width": @402, @"height": @874, @"nativeWidth": @1206, @"nativeHeight": @2622, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512,@1024]},
            @{@"name": @"iPhone 16 Pro Max", @"machine": @"iPhone17,2", @"model": @"D94AP", @"width": @440, @"height": @956, @"nativeWidth": @1320, @"nativeHeight": @2868, @"scale": @3, @"memory": @8192, @"disks": @[@256,@512,@1024]},
            @{@"name": @"iPhone 16e", @"machine": @"iPhone17,5", @"model": @"V59AP", @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 17", @"machine": @"iPhone18,3", @"model": @"V57AP", @"width": @402, @"height": @874, @"nativeWidth": @1206, @"nativeHeight": @2622, @"scale": @3, @"memory": @8192, @"disks": @[@256,@512]},
            @{@"name": @"iPhone 17 Pro", @"machine": @"iPhone18,1", @"model": @"V53AP", @"width": @402, @"height": @874, @"nativeWidth": @1206, @"nativeHeight": @2622, @"scale": @3, @"memory": @12288, @"disks": @[@256,@512,@1024]},
            @{@"name": @"iPhone 17 Pro Max", @"machine": @"iPhone18,2", @"model": @"V54AP", @"width": @440, @"height": @956, @"nativeWidth": @1320, @"nativeHeight": @2868, @"scale": @3, @"memory": @12288, @"disks": @[@256,@512,@1024]},
            @{@"name": @"iPhone 17e", @"machine": @"iPhone18,5", @"model": @"V159AP", @"width": @390, @"height": @844, @"nativeWidth": @1170, @"nativeHeight": @2532, @"scale": @3, @"memory": @8192, @"disks": @[@128,@256,@512]},
            @{@"name": @"iPhone 18 Pro", @"machine": @"iPhone19,2", @"model": @"V63AP", @"width": @402, @"height": @874, @"nativeWidth": @1206, @"nativeHeight": @2622, @"scale": @3, @"memory": @12288, @"disks": @[@256,@512,@1024,@2048]},
            @{@"name": @"iPhone 18 Pro Max", @"machine": @"iPhone19,7", @"model": @"V64sAP", @"width": @440, @"height": @956, @"nativeWidth": @1320, @"nativeHeight": @2868, @"scale": @3, @"memory": @12288, @"disks": @[@256,@512,@1024,@2048]}
        ];
    });
    return profiles;
}

static NSArray<NSDictionary *> *BDSUnifiedDeviceProfiles(void) {
    return BDSDeviceProfiles();
}

// iPhone SE2 只作为兼容记录保留在机型池里，不参与随机抽取；池 29 条、可抽取 28 款。
static NSArray<NSDictionary *> *BDSRandomEligibleProfiles(void) {
    static NSArray<NSDictionary *> *eligible;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableArray<NSDictionary *> *list = [NSMutableArray array];
        for (NSDictionary *device in BDSDeviceProfiles()) {
            if ([device[@"machine"] isEqualToString:@"iPhone12,8"]) continue;
            [list addObject:device];
        }
        eligible = [list copy];
    });
    return eligible;
}

static NSString *BDSDeviceRangeName(void) {
    return [NSString stringWithFormat:@"统一随机（%lu款）",
            (unsigned long)BDSRandomEligibleProfiles().count];
}

static NSDictionary *BDSSystem(NSString *version, NSString *build) {
    return @{@"version": version, @"build": build};
}

static NSArray<NSDictionary *> *BDSSystemProfiles(void) {
    static NSArray<NSDictionary *> *profiles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        profiles = @[
            BDSSystem(@"15.0", @"19A346"), BDSSystem(@"15.0.2", @"19A404"),
            BDSSystem(@"15.1.1", @"19B81"), BDSSystem(@"15.2.1", @"19C63"),
            BDSSystem(@"15.3", @"19D50"), BDSSystem(@"15.3.1", @"19D52"),
            BDSSystem(@"15.4", @"19E241"), BDSSystem(@"15.4.1", @"19E258"),
            BDSSystem(@"15.5", @"19F77"), BDSSystem(@"15.6", @"19G71"),
            BDSSystem(@"15.6.1", @"19G82"), BDSSystem(@"15.7", @"19H12"),
            BDSSystem(@"15.7.1", @"19H117"),
            BDSSystem(@"16.0", @"20A362"), BDSSystem(@"16.0.2", @"20A380"),
            BDSSystem(@"16.0.3", @"20A392"), BDSSystem(@"16.1", @"20B82"),
            BDSSystem(@"16.1.1", @"20B101"), BDSSystem(@"16.1.2", @"20B110"),
            BDSSystem(@"16.2", @"20C65"), BDSSystem(@"16.3", @"20D47"),
            BDSSystem(@"16.3.1", @"20D67"), BDSSystem(@"16.4", @"20E247"),
            BDSSystem(@"16.4.1", @"20E252"), BDSSystem(@"16.5", @"20F66"),
            BDSSystem(@"16.5.1", @"20F75"), BDSSystem(@"16.6", @"20G75"),
            BDSSystem(@"16.6.1", @"20G81"), BDSSystem(@"16.7", @"20H19"),
            BDSSystem(@"16.7.1", @"20H30"), BDSSystem(@"16.7.2", @"20H115"),
            BDSSystem(@"16.7.15", @"20H380"), BDSSystem(@"16.7.16", @"20H392"),
            BDSSystem(@"17.0", @"21A329"), BDSSystem(@"17.0.1", @"21A340"),
            BDSSystem(@"17.0.2", @"21A351"), BDSSystem(@"17.0.3", @"21A360"),
            BDSSystem(@"17.1", @"21B74"), BDSSystem(@"17.1.1", @"21B91"),
            BDSSystem(@"17.1.2", @"21B101"), BDSSystem(@"17.2", @"21C62"),
            BDSSystem(@"17.2.1", @"21C66"), BDSSystem(@"17.3", @"21D50"),
            BDSSystem(@"17.3.1", @"21D61"), BDSSystem(@"17.4", @"21E219"),
            BDSSystem(@"17.4.1", @"21E236"), BDSSystem(@"17.5", @"21F79"),
            BDSSystem(@"17.5.1", @"21F90"), BDSSystem(@"17.6", @"21G80"),
            BDSSystem(@"17.6.1", @"21G93"), BDSSystem(@"17.7", @"21H16"),
            BDSSystem(@"17.7.1", @"21H216"), BDSSystem(@"17.7.2", @"21H221"),
            BDSSystem(@"18.0", @"22A3354"), BDSSystem(@"18.0.1", @"22A3370"),
            BDSSystem(@"18.1", @"22B83"), BDSSystem(@"18.1.1", @"22B91"),
            BDSSystem(@"18.2", @"22C152"), BDSSystem(@"18.2.1", @"22C161"),
            BDSSystem(@"18.3", @"22D63"), BDSSystem(@"18.3.1", @"22D72"),
            BDSSystem(@"18.3.2", @"22D82"), BDSSystem(@"18.4", @"22E240"),
            BDSSystem(@"18.4.1", @"22E252"), BDSSystem(@"18.5", @"22F76"),
            BDSSystem(@"18.6", @"22G86"), BDSSystem(@"18.6.1", @"22G90"),
            BDSSystem(@"18.6.2", @"22G100"), BDSSystem(@"18.7", @"22H20"),
            BDSSystem(@"18.7.1", @"22H31"), BDSSystem(@"18.7.2", @"22H123"),
            BDSSystem(@"18.7.9", @"22H355"), BDSSystem(@"18.7.10", @"22H374"),
            BDSSystem(@"26.4.2", @"23E261"), BDSSystem(@"26.5", @"23F77"),
            BDSSystem(@"26.5.2", @"23F84"), BDSSystem(@"26.6", @"23G71"),
            BDSSystem(@"26.6.1", @"23G83"),
            BDSSystem(@"27.0", @"24A437"), BDSSystem(@"27.0.1", @"24A446"),
            BDSSystem(@"27.2", @"24B119"), BDSSystem(@"27.2.1", @"24B156")
        ];
    });
    return profiles;
}

static NSInteger BDSMaxRandomOSMajorForMachine(NSString *machine) {
    if ([machine hasPrefix:@"iPhone10,"]) return 16;
    if ([machine hasPrefix:@"iPhone11,"]) return 18;
    if ([machine hasPrefix:@"iPhone19,"]) return 27;
    return 26;
}

static NSString *BDSMinRandomOSForMachine(NSString *machine) {
    if ([machine isEqualToString:@"iPhone14,6"]) return @"15.4";
    if ([machine isEqualToString:@"iPhone14,7"] ||
        [machine isEqualToString:@"iPhone15,2"] ||
        [machine isEqualToString:@"iPhone15,3"]) return @"16.0";
    if ([machine isEqualToString:@"iPhone14,8"]) return @"16.0.2";
    if ([machine isEqualToString:@"iPhone15,4"] ||
        [machine isEqualToString:@"iPhone15,5"] ||
        [machine hasPrefix:@"iPhone16,"]) return @"17.0";
    if ([machine isEqualToString:@"iPhone17,5"]) return @"18.3.1";
    if ([machine hasPrefix:@"iPhone17,"]) return @"18.0";
    if ([machine isEqualToString:@"iPhone18,5"]) return @"26.3.1";
    if ([machine hasPrefix:@"iPhone18,"]) return @"26.0";
    if ([machine hasPrefix:@"iPhone19,"]) return @"27.0";
    return @"15.0";
}

static NSArray<NSDictionary *> *BDSSystemProfilesForDevice(NSDictionary *device) {
    NSString *machine = [device[@"machine"] isKindOfClass:[NSString class]] ? device[@"machine"] : @"";
    NSString *minimum = BDSMinRandomOSForMachine(machine);
    NSInteger maxMajor = BDSMaxRandomOSMajorForMachine(machine);
    NSMutableArray<NSDictionary *> *compatible = [NSMutableArray array];
    for (NSDictionary *profile in BDSSystemProfiles()) {
        NSString *version = [profile[@"version"] isKindOfClass:[NSString class]] ? profile[@"version"] : @"";
        if ([version compare:minimum options:NSNumericSearch] == NSOrderedAscending) continue;
        if (version.integerValue > maxMajor) continue;
        if (([version hasPrefix:@"16.7.15"] || [version hasPrefix:@"16.7.16"]) &&
            ![machine hasPrefix:@"iPhone10,"]) continue;
        if (([version hasPrefix:@"18.7.9"] || [version hasPrefix:@"18.7.10"]) &&
            ![machine hasPrefix:@"iPhone11,"]) continue;
        if (version.integerValue == 26 &&
            ([machine hasPrefix:@"iPhone10,"] || [machine hasPrefix:@"iPhone11,"])) continue;
        if (version.integerValue == 27 && ![machine hasPrefix:@"iPhone19,"]) continue;
        [compatible addObject:profile];
    }
    // Defensive fallback: a malformed/unknown profile must not make randomization crash.
    return compatible.count ? compatible : BDSSystemProfiles();
}

static NSDictionary *BDSRandomSystemProfileForDevice(NSDictionary *device) {
    NSArray<NSDictionary *> *compatible = BDSSystemProfilesForDevice(device);
    NSMutableDictionary<NSNumber *, NSMutableArray<NSDictionary *> *> *byMajor = [NSMutableDictionary dictionary];
    for (NSDictionary *profile in compatible) {
        NSString *version = [profile[@"version"] isKindOfClass:[NSString class]] ? profile[@"version"] : @"";
        NSNumber *major = @(version.integerValue);
        if (!byMajor[major]) byMajor[major] = [NSMutableArray array];
        [byMajor[major] addObject:profile];
    }
    NSArray<NSNumber *> *majors = [[byMajor allKeys] sortedArrayUsingSelector:@selector(compare:)];
    if (!majors.count) return BDSSystemProfiles().firstObject;
    NSNumber *major = majors[arc4random_uniform((uint32_t)majors.count)];
    NSArray<NSDictionary *> *versions = byMajor[major];
    return versions[arc4random_uniform((uint32_t)versions.count)];
}

static NSDictionary *BDSRandomCarrierValues(void) {
    NSArray<NSDictionary *> *carriers = @[
        @{@"carrierName": @"中国移动", @"mcc": @"460", @"mnc": @"00", @"isoCountryCode": @"cn"},
        @{@"carrierName": @"中国联通", @"mcc": @"460", @"mnc": @"01", @"isoCountryCode": @"cn"},
        @{@"carrierName": @"中国电信", @"mcc": @"460", @"mnc": @"03", @"isoCountryCode": @"cn"}
    ];
    return carriers[arc4random_uniform((uint32_t)carriers.count)];
}

// 屏幕参数同步到百度侧出口（只改 B 层，UIScreen 保持真机）。
//
// 百度读屏幕尺寸只走这几个出口（2026-09-30 用只读探针在真机实测确认）：
//   BaiduMobStatDeviceInfo +getScreenResolution   -> 物理像素
//   UIDevice +bp_resolution                       -> "高_宽"
//   BDPTalosBaseInfo +platformInfo / +getBasicPlatformInfo
//                                                 -> windowInfo / screenInfo
//   BBASMPlugin +getConstantSystemInfoDictionary  -> pixelRatio / devicePixelRatio
//   BBASMPlugin +getSystemInfoWithAppID:cardID:   -> screenWidth/Height/windowWidth
// 这些出口的改写由定向屏幕开关驱动，所以一键基础把抽中机型的屏幕几何
// 同步进定向屏幕键，并只打开这一个子开关：
//   - UIScreen 不装钩子，界面绝不会错版
//   - statusBarHeight / 安全区由 tg_status_bar() 按同一机型推算，保持自洽
//   - 其余开关与定向项目一律不动
// 系统版本同步到定向侧。
//
// 百度侧 UA 的 CPU 段由 tg_rewrite_ua 改写，而它读的是 targetedUASystemVersion；
// 这个键（以及 targetedSystemVersion/Build、targetedUASystemBuild）一键基础从来没写过，
// 一直停在模板默认值 15.4.1 —— 于是 UA 里被写成 15_1，和配置的 systemVersion 毫无关系，
// 反而制造出“同一段 UA 两个系统号”。这里把抽中机型的版本/build 一并写入。
//
// 只写值，不打开任何定向开关（定向系统 / 机型 / Push 的开关一律不动）。
static NSDictionary *BDSBaiduSystemSyncValues(NSDictionary *system) {
    if (![system isKindOfClass:NSDictionary.class]) return @{};
    NSString *ver = system[@"version"], *build = system[@"build"];
    if (![ver isKindOfClass:NSString.class] || !ver.length) return @{};
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    values[@"targetedSystemVersion"] = ver;
    values[@"targetedUASystemVersion"] = ver;
    if ([build isKindOfClass:NSString.class] && build.length) {
        values[@"targetedSystemBuild"] = build;
        values[@"targetedUASystemBuild"] = build;
    }
    return values;
}

static NSDictionary *BDSBaiduScreenSyncValues(NSDictionary *device) {
    if (![device isKindOfClass:NSDictionary.class]) return @{};
    NSNumber *w = device[@"width"], *h = device[@"height"], *scale = device[@"scale"];
    if (![w isKindOfClass:NSNumber.class] || ![h isKindOfClass:NSNumber.class] ||
        ![scale isKindOfClass:NSNumber.class]) return @{};
    NSNumber *nw = [device[@"nativeWidth"] isKindOfClass:NSNumber.class]
        ? device[@"nativeWidth"] : @(w.integerValue * scale.integerValue);
    NSNumber *nh = [device[@"nativeHeight"] isKindOfClass:NSNumber.class]
        ? device[@"nativeHeight"] : @(h.integerValue * scale.integerValue);
    NSString *machine = [device[@"machine"] isKindOfClass:NSString.class] && [device[@"machine"] length]
        ? device[@"machine"] : @"iPhone14,6";
    return @{
        @"targetedScreenHwMachine": machine,
        @"targetedScreenWidth": w,
        @"targetedScreenHeight": h,
        @"targetedScreenScale": scale,
        @"targetedNativeScreenWidth": nw,
        @"targetedNativeScreenHeight": nh,
        @"spoofBaiduTargetedScreen": @YES,
        // UA 里的 CPU 段系统号也要跟上配置值：百度按配置填 (Baidu; P2 16.3)，
        // 而 CPU 段读的是真机，不改就会出现同段 UA 两个系统号（自证被改过）。
        // 走的是与屏幕相同的已验证通路：写定向键 + 打开对应子开关。
        // 只影响 tg_rewrite_ua 覆盖的那几处百度出口，不影响“自定义 User-Agent”。
        @"spoofBaiduTargetedUA": @YES,
    };
}

// 为已经选定的机型/iOS 组合生成一套基础参数。
// 这里只生成基础参数。开关初始化由 BDSApplyInitialDefaults 单独处理。
static NSMutableDictionary *BDSRandomBaseValuesForPair(NSDictionary *device,
                                                       NSDictionary *system,
                                                       BOOL enableCommonAdvanced) {
    if (![device isKindOfClass:NSDictionary.class] || ![system isKindOfClass:NSDictionary.class]) {
        return nil;
    }
    NSArray<NSNumber *> *disks = device[@"disks"];
    if (![disks isKindOfClass:NSArray.class] || !disks.count) return nil;
    NSNumber *disk = disks[arc4random_uniform((uint32_t)disks.count)];

    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    // 设备名按真人习惯随机。原来用 "iPhone-" + 6 位十六进制，是明显的程序生成特征，
    // 而且 UIDevice.name / NSProcessInfo.hostName / kern.hostname 三个出口都会读它。
    NSString *deviceName = BDSRandomDeviceNameForModel(device[@"name"]);
    // 保持本机真实屏幕，避免随机到大屏机型后界面被放大或缩小。
    (void)enableCommonAdvanced;
    // 兼容风险测试 4 项不在这里修改：Keychain、User-Agent、App Group、WebKit Cookie。
    values[@"deviceProfileName"] = device[@"name"];
    values[@"deviceModel"] = @"iPhone";
    values[@"marketingModel"] = @"iPhone";
    values[@"systemVersion"] = system[@"version"];
    values[@"systemBuild"] = system[@"build"];
    values[@"kernOSVersion"] = system[@"build"];
    values[@"hwMachine"] = device[@"machine"];
    values[@"hwModel"] = device[@"model"];
    values[@"memorySize"] = device[@"memory"];
    values[@"diskSize"] = disk;
    values[@"deviceName"] = deviceName;
    values[@"kernHostname"] = deviceName;
    values[@"screenWidth"] = device[@"width"];
    values[@"screenHeight"] = device[@"height"];
    values[@"screenScale"] = device[@"scale"];
    values[@"nativeScreenWidth"] = device[@"nativeWidth"];
    values[@"nativeScreenHeight"] = device[@"nativeHeight"];
    [values addEntriesFromDictionary:BDSBaiduScreenSyncValues(device)];
    [values addEntriesFromDictionary:BDSBaiduSystemSyncValues(system)];
    values[@"bootTimeOffsetSeconds"] = @(BDSRandomBootOffsetSeconds());
    // WiFi SSID 也一起随机：CNCopyCurrentNetworkInfo 钩子只在 wifiSSID 非空时
    // 返回伪造值，留空则返回 NULL。配一个常见名字，让结果更像普通用户。
    NSDictionary *wifi = BDSRandomWiFiPair();
    values[@"wifiSSID"] = wifi[@"ssid"];
    values[@"wifiBSSID"] = wifi[@"bssid"];
    values[@"diskFreePercent"] = @(BDSRandomDiskFreePercent());
    // 电池：总一键 / 一键基础换当天电量和两档速度。
    // 当天 40~90%，最低 25%。开着每 1% 用 600~1200 秒，关掉每 1% 用 2400~5400 秒。
    {
        NSInteger basePct = bds_battery_random_day_pct();
        NSInteger activeSp = bds_battery_random_active_seconds();
        NSInteger idleSp = bds_battery_random_idle_seconds();
        long long now = (long long)NSDate.date.timeIntervalSince1970;
        values[@"batteryBasePct"] = @(basePct);
        values[@"batteryFloorPct"] = @25;
        values[@"batterySecondsPerPct"] = @(activeSp);
        values[@"batteryIdleSecondsPerPct"] = @(idleSp);
        values[@"batteryBaseTime"] = @(now);
        values[@"batteryLastMilli"] = @(basePct * 100);
        values[@"batteryLastTime"] = @(now);
        values[@"batteryDayKey"] = bds_battery_today_key();
    }
    values[@"installListOn"] = BDSRandomInstallList();
    return values;
}

// 最近一次一键基础抽中的机型与 iOS 资料。randomizeBasicProfile 在开关组循环之后
// 需要它们来补写屏幕与系统参数（相关开关会被循环覆盖，只能放到最后写）。
static NSDictionary *g_lastBasicDevice = nil;
static NSDictionary *g_lastBasicSystem = nil;

static NSDictionary *BDSRandomBasicProfileValues(void) {
    NSMutableArray<NSDictionary *> *allDevices = [BDSRandomEligibleProfiles() mutableCopy];
    NSString *current = cfgStr(@"hwMachine", @"");
    [allDevices filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *d, NSDictionary *bindings) { (void)bindings; return ![d[@"machine"] isEqual:current]; }]];
    if (!allDevices.count) return @{};
    NSDictionary *device = allDevices[arc4random_uniform((uint32_t)allDevices.count)];
    NSDictionary *system = BDSRandomSystemProfileForDevice(device);
    g_lastBasicDevice = device;
    g_lastBasicSystem = system;
    NSMutableDictionary *values = BDSRandomBaseValuesForPair(device, system, YES);
    if (!values.count) return @{};
    BDSMarkRandomModeRun(values, @"basic");
    return values;
}

static NSArray<NSString *> *BDSTargetedChildKeys(void) {
    static NSArray<NSString *> *keys;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        keys = @[@"spoofBaiduTargetedSystem", @"spoofBaiduTargetedModel",
                 @"spoofBaiduTargetedScreen", @"spoofBaiduTargetedUA",
                 @"spoofBaiduTargetedPush"];
    });
    return keys;
}

static BOOL BDSAnyTargetedChildEnabled(void) {
    for (NSString *key in BDSTargetedChildKeys()) {
        if (cfgBool(key, NO)) return YES;
    }
    return NO;
}

// 先选择、再随机：只更新已开启的定向类别；未选类别的参数和值均保持不变。
// 一次操作只抽取一个兼容机型/iOS 组合，因此同时选中的类别彼此一致。
static NSDictionary *BDSRandomTargetedProfileValues(void) {
    if (!BDSAnyTargetedChildEnabled()) return @{};
    NSArray<NSDictionary *> *allDevices = BDSRandomEligibleProfiles();
    if (!allDevices.count) return @{};
    NSDictionary *device = allDevices[arc4random_uniform((uint32_t)allDevices.count)];
    NSDictionary *system = BDSRandomSystemProfileForDevice(device);
    if (!system.count) return @{};

    NSMutableDictionary *values = [@{

        @"spoofBaiduTargeted": @YES,
        @"targetedGeneratedAt": @((long long)NSDate.date.timeIntervalSince1970),
        @"didRandomizeTargeted": @YES
    } mutableCopy];
    if (cfgBool(@"spoofBaiduTargetedSystem", NO)) {

        values[@"targetedSystemVersion"] = system[@"version"] ?: @"15.4.1";
        values[@"targetedSystemBuild"] = system[@"build"] ?: @"19E258";
    }
    if (cfgBool(@"spoofBaiduTargetedModel", NO)) {

        values[@"targetedDeviceProfileName"] = device[@"name"] ?: @"iPhone";
        values[@"targetedHwMachine"] = device[@"machine"] ?: @"iPhone14,6";
        values[@"targetedHwModel"] = device[@"model"] ?: @"D49AP";
    }
    if (cfgBool(@"spoofBaiduTargetedScreen", NO)) {

        values[@"targetedScreenHwMachine"] = device[@"machine"];
        values[@"targetedScreenWidth"] = device[@"width"] ?: @375;
        values[@"targetedScreenHeight"] = device[@"height"] ?: @667;
        values[@"targetedScreenScale"] = device[@"scale"] ?: @2;
        values[@"targetedNativeScreenWidth"] = device[@"nativeWidth"] ?: @750;
        values[@"targetedNativeScreenHeight"] = device[@"nativeHeight"] ?: @1334;
    }
    if (cfgBool(@"spoofBaiduTargetedUA", NO)) {
        values[@"targetedUASystemVersion"] = system[@"version"] ?: @"15.4.1";
        values[@"targetedUASystemBuild"] = system[@"build"] ?: @"19E258";
    }
    if (cfgBool(@"spoofBaiduTargetedPush", NO)) {
        values[@"targetedPushDeviceProfileName"] = device[@"name"] ?: @"iPhone";
        values[@"targetedPushHwMachine"] = device[@"machine"] ?: @"iPhone14,6";
        values[@"targetedPushHwModel"] = device[@"model"] ?: @"D49AP";
    }
    return values;
}

static NSString *BDSRandomRunText(NSString *mode) {
    return BDSRandomModeWasRun(g_config, mode) ? @"已执行一键随机" : @"尚未执行一键随机";
}

static NSString *BDSConfigLead(void) {
    NSString *model = cfgStr(@"deviceProfileName", cfgStr(@"hwMachine", @"未设置"));
    NSString *ver = cfgStr(@"systemVersion", @"未设置");
    if (!cfgBool(@"enabled", NO)) {
        return [NSString stringWithFormat:@"%@ · iOS %@（已关）", model, ver];
    }
    return [NSString stringWithFormat:@"%@ · iOS %@", model, ver];
}

static NSString *BDSConfigRest(void) {
    NSString *ip = cfgStr(@"localIP", @"");
    NSString *ipText = ip.length ? ip : @"未抽 IP";
    NSString *batText = cfgBool(@"spoofBattery", NO)
        ? [NSString stringWithFormat:@"电量 %ld%%", (long)lroundf(bds_battery_level() * 100.0f)]
        : @"电量真机";
    return [NSString stringWithFormat:@"IP %@ · %@ · 12.08.02", ipText, batText];
}

static NSString *BDSConfigSummary(void) {
    return [[BDSConfigLead() stringByAppendingString:@"\n\n"] stringByAppendingString:BDSConfigRest()];
}

#pragma mark - 【八、六级 UI】设备标识只读明文探针（神级专项，不改值）

// 写/删/动作类方法黑名单：只按「方法名前缀」判断，避免 contains 误伤
// cuidFromStorage（含 store）、cuidAddingPercentEscapes（含 add）这类只读 getter。
// 带参数的写方法已由「不含冒号」规则排除，这里再拦无参的动作类方法。
static BOOL bds_probe_is_dangerous(NSString *sel) {
    static NSArray *badPrefixes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        badPrefixes = @[@"delete", @"set", @"save", @"write", @"erase", @"reset", @"clear",
                        @"remove", @"regist", @"sync", @"clean", @"flush", @"commit", @"send",
                        @"post", @"upload", @"apply", @"launch", @"enable", @"disable",
                        @"start", @"request", @"update", @"create", @"migrat", @"store",
                        @"add", @"put", @"refresh", @"report", @"track", @"close", @"init",
                        @"preinit", @"new", @"build", @"generat", @"fetch", @"modify",
                        @"change", @"make"];
    });
    NSString *l = sel.lowercaseString;
    for (NSString *p in badPrefixes) {
        if ([l hasPrefix:p]) return YES;
    }
    return NO;
}

// 调用某对象的无参方法，返回可读字符串（不改变任何返回值，纯只读）
static NSString *bds_probe_obj_value(id target, NSString *selName) {
    if (!target) return @"(无目标)";
    SEL s = NSSelectorFromString(selName);
    if (!s || ![target respondsToSelector:s]) return @"(无此方法)";
    @try {
        IMP imp = [target methodForSelector:s];
        if (!imp) return @"(无 IMP)";
        id r = ((id(*)(id, SEL))imp)(target, s);
        if (!r) return @"(nil)";
        if ([r isKindOfClass:NSString.class]) {
            NSString *str = (NSString *)r;
            return [NSString stringWithFormat:@"%@\n      ［len=%lu，%@空格］",
                    str, (unsigned long)str.length,
                    [str rangeOfString:@" "].location == NSNotFound ? @"无" : @"含"];
        }
        if ([r isKindOfClass:NSDictionary.class]) {
            return [NSString stringWithFormat:@"%@", r];
        }
        if ([r isKindOfClass:NSArray.class]) {
            return [NSString stringWithFormat:@"%@", r];
        }
        if ([r isKindOfClass:NSNumber.class]) {
            return [NSString stringWithFormat:@"%@", r];
        }
        return [NSString stringWithFormat:@"(%@) %@", NSStringFromClass([r class]), r];
    } @catch (NSException *e) {
        return [NSString stringWithFormat:@"[异常 %@: %@]", e.name, e.reason];
    }
}

// 枚举类方法（元类）：无参、返回对象(@)、非危险，逐个真实调用；keywordFilter 非空时只取含关键词的
static void bds_probe_enum_class_methods(NSMutableString *out, NSString *cls,
                                         NSArray *keywordFilter) {
    Class c = objc_getClass(cls.UTF8String);
    if (!c) {
        [out appendFormat:@"\n[%@] 类不存在（未加载）", cls];
        return;
    }
    Class meta = object_getClass(c);
    unsigned int n = 0;
    Method *ms = class_copyMethodList(meta, &n);
    NSMutableArray *sels = [NSMutableArray array];
    for (unsigned i = 0; i < n; i++) {
        SEL s = method_getName(ms[i]);
        NSString *sn = NSStringFromSelector(s);
        if ([sn containsString:@":"]) continue;
        if (bds_probe_is_dangerous(sn)) continue;
        const char *te = method_getTypeEncoding(ms[i]);
        if (!te || te[0] != '@') continue;
        if (keywordFilter) {
            NSString *l = sn.lowercaseString;
            BOOL ok = NO;
            for (NSString *k in keywordFilter) if ([l containsString:k]) { ok = YES; break; }
            if (!ok) continue;
        }
        [sels addObject:sn];
    }
    free(ms);
    [sels sortUsingSelector:@selector(compare:)];
    [out appendFormat:@"\n[%@] %@类方法 %lu 个：", cls,
        keywordFilter ? [NSString stringWithFormat:@"含[%@] ", [keywordFilter componentsJoinedByString:@"/"]] : @"只读",
        (unsigned long)sels.count];
    if (sels.count == 0) [out appendString:@"（无）"];
    for (NSString *sn in sels) {
        [out appendFormat:@"\n  +%@ = %@", sn, bds_probe_obj_value(c, sn)];
    }
}

// 枚举单例实例方法（需要先取单例）
static void bds_probe_enum_instance_methods(NSMutableString *out, NSString *cls,
                                            NSArray *sharedSels, NSArray *keywordFilter) {
    Class c = objc_getClass(cls.UTF8String);
    if (!c) { [out appendFormat:@"\n[%@] 类不存在", cls]; return; }
    id inst = nil;
    for (NSString *ss in sharedSels) {
        SEL s = NSSelectorFromString(ss);
        if (s && [c respondsToSelector:s]) {
            @try {
                id r = ((id(*)(id, SEL))[c methodForSelector:s])(c, s);
                if (r && r != c) { inst = r; break; }
            } @catch (__unused NSException *e) {}
        }
    }
    if (!inst) { [out appendFormat:@"\n[%@] 取不到单例（试过 %@）", cls, [sharedSels componentsJoinedByString:@","]]; return; }
    unsigned int n = 0;
    Method *ms = class_copyMethodList(c, &n);
    NSMutableArray *sels = [NSMutableArray array];
    for (unsigned i = 0; i < n; i++) {
        SEL s = method_getName(ms[i]);
        NSString *sn = NSStringFromSelector(s);
        if ([sn containsString:@":"]) continue;
        if (bds_probe_is_dangerous(sn)) continue;
        const char *te = method_getTypeEncoding(ms[i]);
        if (!te || te[0] != '@') continue;
        if (keywordFilter) {
            NSString *l = sn.lowercaseString;
            BOOL ok = NO;
            for (NSString *k in keywordFilter) if ([l containsString:k]) { ok = YES; break; }
            if (!ok) continue;
        }
        [sels addObject:sn];
    }
    free(ms);
    [sels sortUsingSelector:@selector(compare:)];
    [out appendFormat:@"\n[%@ 单例 %@] 含关键词实例只读方法 %lu 个：", cls, [inst class], (unsigned long)sels.count];
    if (sels.count == 0) [out appendString:@"（无）"];
    for (NSString *sn in sels) {
        [out appendFormat:@"\n  -%@ = %@", sn, bds_probe_obj_value(inst, sn)];
    }
}

// The system alert title reserves a large bottom inset.  Use a compact custom
// header so all five lines remain unchanged while the first action moves up.
#pragma mark - 【七、辅助工具】播放页自动上滑引擎

static const double kBDSSwipeMinSeconds = 125;
static const double kBDSSwipeMaxSeconds = 185;
static const double kBDSBackMinSeconds = 420;
static const double kBDSBackMaxSeconds = 720;

static uint64_t g_bdsSwipeGen = 0;
static NSMutableArray<NSString *> *g_bdsSwipeLog;
static uint64_t g_bdsSwipeUp = 0;
static uint64_t g_bdsSwipeDown = 0;
static uint64_t g_bdsSwipeBack = 0;
static uint64_t g_bdsSwipeClose = 0;
static uint64_t g_bdsUnlockClose = 0;
static uint64_t g_bdsSwipeSkip = 0;
static NSString *g_bdsSwipeLast;
static NSTimeInterval g_bdsSwipeDue = 0;
static NSTimeInterval g_bdsBackDue = 0;
static BOOL g_bdsAdSawPlaying = NO;
static BOOL g_bdsAdSeenNoted = NO;
static NSTimeInterval g_bdsAdCloseAt = 0;
static uint64_t g_bdsClaim = 0;
static BOOL g_bdsClaimSeenNoted = NO;
static BOOL g_bdsClaimHoldNoted = NO;
static NSTimeInterval g_bdsClaimAt = 0;
static NSMutableArray<NSString *> *g_bdsClaimLog;
static BOOL g_bdsSwipeOn = NO; // 每次打开都是关，手动开，不记住。cfgBool(@"autoSwipe", NO)
static BOOL g_bdsMoveOn = NO;   // 上下滑。每次打开都是关。
static BOOL g_bdsBackOn = NO;   // 返回。每次打开都是关。
static BOOL g_bdsTapOn = NO;    // 点击。每次打开都是关。
static double BDSSwipeLo(void);
static double BDSSwipeHi(void);
static double BDSSwipeBackLo(void);
static double BDSSwipeBackHi(void);
static NSMutableArray<NSString *> *g_bdsAdLog;
static NSMutableArray<NSString *> *g_bdsUnlockLog;

static BOOL BDSSwipeTapPoint(UIView *view, CGPoint windowPoint);
static BOOL BDSSwipeShown(UIView *view);

@interface BDSSwipeLook : NSObject
@property(nonatomic,assign) BOOL video;
@property(nonatomic,assign) BOOL rail;
@property(nonatomic,assign) BOOL web;
@property(nonatomic,assign) NSInteger railMarks;
@property(nonatomic,assign) BOOL ad;
@property(nonatomic,assign) BOOL endedText;
@property(nonatomic,strong) AVPlayer *player;
@property(nonatomic,strong) UIButton *closeButton;
@property(nonatomic,assign) BOOL closeNamed;
@property(nonatomic,strong) UIScrollView *feed;
@end
@implementation BDSSwipeLook
@end

static void BDSSwipeResetLog(void) {
    g_bdsSwipeUp = 0;
    g_bdsSwipeDown = 0;
    g_bdsSwipeBack = 0;
    g_bdsSwipeClose = 0;
    g_bdsUnlockClose = 0;
    g_bdsSwipeSkip = 0;
    g_bdsClaim = 0;
    g_bdsClaimSeenNoted = NO;
    g_bdsClaimHoldNoted = NO;
    g_bdsSwipeLast = nil;
    [g_bdsSwipeLog removeAllObjects];
    [g_bdsAdLog removeAllObjects];
    [g_bdsUnlockLog removeAllObjects];
    [g_bdsClaimLog removeAllObjects];
}

static NSString *BDSNoteLine(NSString *what) {
    NSDateComponents *parts = [[NSCalendar currentCalendar] components:NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate:[NSDate date]];
    return [NSString stringWithFormat:@"%02ld:%02ld:%02ld %@",
            (long)parts.hour, (long)parts.minute, (long)parts.second, what ?: @""];
}

static void BDSSwipeNote(NSString *what) {
    if (!g_bdsSwipeLog) g_bdsSwipeLog = [NSMutableArray array];
    g_bdsSwipeLast = BDSNoteLine(what);
    [g_bdsSwipeLog addObject:g_bdsSwipeLast];
    while (g_bdsSwipeLog.count > 12) [g_bdsSwipeLog removeObjectAtIndex:0];
}

static void BDSAdNote(NSString *what) {
    if (!g_bdsAdLog) g_bdsAdLog = [NSMutableArray array];
    [g_bdsAdLog addObject:BDSNoteLine(what)];
    while (g_bdsAdLog.count > 12) [g_bdsAdLog removeObjectAtIndex:0];
}

static void BDSUnlockNote(NSString *what) {
    if (!g_bdsUnlockLog) g_bdsUnlockLog = [NSMutableArray array];
    [g_bdsUnlockLog addObject:BDSNoteLine(what)];
    while (g_bdsUnlockLog.count > 12) [g_bdsUnlockLog removeObjectAtIndex:0];
}

static void BDSClaimNote(NSString *what) {
    if (!g_bdsClaimLog) g_bdsClaimLog = [NSMutableArray array];
    [g_bdsClaimLog addObject:BDSNoteLine(what)];
    while (g_bdsClaimLog.count > 12) [g_bdsClaimLog removeObjectAtIndex:0];
}

static void BDSAppendRecent(NSMutableString *text, NSArray<NSString *> *log) {
    if (!log.count) {
        [text appendString:@"\n最近：还没有"];
        return;
    }
    [text appendString:@"\n最近："];
    for (NSString *line in log) [text appendFormat:@"\n%@", line];
}

static NSString *BDSSwipeDiagnostics(void) {
    NSMutableString *text = [NSMutableString string];
    [text appendFormat:@"\n\n--- 第一部分 上滑和返回 ---\n总开关：%@  上下滑：%@  返回：%@  点击：%@",
     g_bdsSwipeOn ? @"开" : @"关", g_bdsMoveOn ? @"开" : @"关",
     g_bdsBackOn ? @"开" : @"关", g_bdsTapOn ? @"开" : @"关"];
    [text appendFormat:@"\n上下滑 %.0f–%.0f 秒，返回 %.0f–%.0f 秒。100 次里 5 次向下。",
     BDSSwipeLo(), BDSSwipeHi(), BDSSwipeBackLo(), BDSSwipeBackHi()];
    [text appendFormat:@"\n上滑 %llu  下滑 %llu  返回 %llu  跳过 %llu",
     (unsigned long long)g_bdsSwipeUp, (unsigned long long)g_bdsSwipeDown,
     (unsigned long long)g_bdsSwipeBack, (unsigned long long)g_bdsSwipeSkip];
    BDSAppendRecent(text, g_bdsSwipeLog);
    [text appendString:@"\n\n--- 第二部分 广告出现后的 X 或关闭 = 广告关闭 ---"];
    [text appendFormat:@"\n关闭 %llu", (unsigned long long)g_bdsSwipeClose];
    BDSAppendRecent(text, g_bdsAdLog);
    [text appendString:@"\n\n--- 第三部分 已解锁付费章节 = 倒三角或返回 ---"];
    [text appendFormat:@"\n关闭 %llu", (unsigned long long)g_bdsUnlockClose];
    BDSAppendRecent(text, g_bdsUnlockLog);
    [text appendString:@"\n\n--- 第四部分 连续看视频奖励 = 立即领取 ---"];
    [text appendFormat:@"\n领取 %llu", (unsigned long long)g_bdsClaim];
    BDSAppendRecent(text, g_bdsClaimLog);
    return text;
}

static NSTimeInterval BDSSwipeDelay(double lo, double hi) {
    double span = hi - lo;
    if (span < 0) span = 0;
    uint32_t steps = (uint32_t)(span * 10.0);
    return lo + (arc4random_uniform(steps + 1) / 10.0);
}

static double BDSSwipeCfgSeconds(NSString *key, double fallback) {
    NSInteger value = cfgInt(key, (NSInteger)fallback);
    if (value < 1 || value > 7200) return fallback;
    return (double)value;
}
static double BDSSwipeLo(void) {
    double lo = BDSSwipeCfgSeconds(@"swipeMinSeconds", kBDSSwipeMinSeconds);
    double hi = BDSSwipeCfgSeconds(@"swipeMaxSeconds", kBDSSwipeMaxSeconds);
    return lo < hi ? lo : kBDSSwipeMinSeconds;
}
static double BDSSwipeHi(void) {
    double lo = BDSSwipeCfgSeconds(@"swipeMinSeconds", kBDSSwipeMinSeconds);
    double hi = BDSSwipeCfgSeconds(@"swipeMaxSeconds", kBDSSwipeMaxSeconds);
    return lo < hi ? hi : kBDSSwipeMaxSeconds;
}
static double BDSSwipeBackLo(void) {
    double lo = BDSSwipeCfgSeconds(@"backMinSeconds", kBDSBackMinSeconds);
    double hi = BDSSwipeCfgSeconds(@"backMaxSeconds", kBDSBackMaxSeconds);
    return lo < hi ? lo : kBDSBackMinSeconds;
}
static double BDSSwipeBackHi(void) {
    double lo = BDSSwipeCfgSeconds(@"backMinSeconds", kBDSBackMinSeconds);
    double hi = BDSSwipeCfgSeconds(@"backMaxSeconds", kBDSBackMaxSeconds);
    return lo < hi ? hi : kBDSBackMaxSeconds;
}

static UIWindow *BDSSwipeContentWindow(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        if (scene.activationState != UISceneActivationStateForegroundActive &&
            scene.activationState != UISceneActivationStateForegroundInactive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window == overlay || window.hidden || window.alpha < 0.05) continue;
            if (window.windowLevel > UIWindowLevelNormal) continue;
            if (window.rootViewController && window.isKeyWindow) return window;
            if (!fallback && window.rootViewController) fallback = window;
        }
    }
    return fallback;
}

static void BDSSwipeAddWindow(NSMutableArray<UIWindow *> *list, UIWindow *window, UIWindow *overlay) {
    if (!list || !window || window == overlay || window.hidden || window.alpha < 0.05) return;
    if (!window.rootViewController && window.subviews.count == 0) return;
    if ([list containsObject:window]) return;
    [list addObject:window];
}

static NSArray<UIWindow *> *BDSSwipeVisibleWindows(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    NSMutableArray<UIWindow *> *list = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            BDSSwipeAddWindow(list, window, overlay);
        }
    }
    for (UIWindow *window in UIApplication.sharedApplication.windows) {
        BDSSwipeAddWindow(list, window, overlay);
    }
    return list;
}

static BOOL BDSSwipePanelOpen(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    return overlay.rootViewController.presentedViewController != nil;
}

static BOOL BDSSwipeOnScreen(UIView *view, UIWindow *window) {
    if (!view || view.hidden || view.alpha < 0.05 || !view.window || !window) return NO;
    CGRect box = [view convertRect:view.bounds toView:window];
    return box.size.width > 1 && box.size.height > 1 && CGRectIntersectsRect(box, window.bounds);
}

static NSString *BDSSwipeViewText(UIView *view) {
    NSString *text = nil;
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        text = label.text.length ? label.text : label.attributedText.string;
    } else if ([view isKindOfClass:UIButton.class]) {
        UIButton *button = (UIButton *)view;
        text = button.currentTitle.length ? button.currentTitle : button.currentAttributedTitle.string;
    } else if ([view respondsToSelector:@selector(text)]) {
        id value = ((id (*)(id, SEL))objc_msgSend)(view, @selector(text));
        if ([value isKindOfClass:NSString.class]) text = value;
    }
    if (!text.length && [view respondsToSelector:@selector(attributedText)]) {
        id value = ((id (*)(id, SEL))objc_msgSend)(view, @selector(attributedText));
        if ([value isKindOfClass:NSAttributedString.class]) text = ((NSAttributedString *)value).string;
    }
    if (!text.length) {
        NSString *label = view.accessibilityLabel;
        if (label.length > 0 && label.length <= 8) text = label;
    }
    return text;
}

static BOOL BDSSwipeInsideWeb(UIView *view) {
    for (UIView *item = view; item; item = item.superview) {
        if ([item isKindOfClass:WKWebView.class]) return YES;
    }
    return NO;
}

static NSInteger BDSSwipeItemCount(UIScrollView *scroll) {
    if (![scroll isKindOfClass:UICollectionView.class]) return 0;
    UICollectionView *collection = (UICollectionView *)scroll;
    NSInteger total = 0;
    NSInteger sections = collection.numberOfSections;
    if (sections > 8) sections = 8;
    for (NSInteger section = 0; section < sections; section++) {
        total += [collection numberOfItemsInSection:section];
    }
    return total;
}

static UITabBar *BDSSwipeFindTabBar(UIView *view, int depth) {
    if (!view || depth > 24) return nil;
    if ([view isKindOfClass:UITabBar.class]) return (UITabBar *)view;
    for (UIView *sub in view.subviews) {
        UITabBar *bar = BDSSwipeFindTabBar(sub, depth + 1);
        if (bar) return bar;
    }
    return nil;
}

static BOOL BDSSwipeHomeVisible(UIWindow *window) {
    UITabBar *bar = BDSSwipeFindTabBar(window, 0);
    if (!bar || bar.hidden || bar.alpha < 0.4 || !bar.window) return NO;
    for (UIView *view = bar; view; view = view.superview) {
        if (view.hidden || view.alpha < 0.05) return NO;
    }
    CGRect frame = [bar convertRect:bar.bounds toView:window];
    if (frame.size.height < 20 || frame.size.width < window.bounds.size.width * 0.5) return NO;
    if (CGRectGetMinY(frame) < window.bounds.size.height * 0.70) return NO;
    CGPoint mid = CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame));
    if (!CGRectContainsPoint(window.bounds, mid)) return NO;
    UIView *hit = [window hitTest:mid withEvent:nil];
    while (hit && hit != bar) hit = hit.superview;
    return hit == bar;
}

static BOOL BDSSwipeBottomIsHome(UIView *view, UIWindow *window, int depth, NSInteger *hits) {
    if (!view || !window || !hits || depth > 32 || view.hidden || view.alpha < 0.05) return hits && *hits >= 2;
    if (BDSSwipeOnScreen(view, window)) {
        NSString *text = BDSSwipeViewText(view);
        if (text.length && text.length <= 4) {
            CGRect box = [view convertRect:view.bounds toView:window];
            if (CGRectGetMidY(box) > window.bounds.size.height * 0.82) {
                if ([text isEqualToString:@"百度"] || [text isEqualToString:@"视频"] ||
                    [text isEqualToString:@"游戏"] || [text isEqualToString:@"我的"]) {
                    (*hits)++;
                }
            }
        }
    }
    if (*hits >= 2) return YES;
    for (UIView *sub in view.subviews) {
        if (BDSSwipeBottomIsHome(sub, window, depth + 1, hits)) return YES;
    }
    return NO;
}

static AVPlayer *BDSSwipeFindPlayer(CALayer *layer, CGSize screen, BOOL *fullscreen, int depth) {
    if (!layer || depth > 16) return nil;
    AVPlayer *found = nil;
    if ([layer isKindOfClass:AVPlayerLayer.class]) {
        AVPlayerLayer *playerLayer = (AVPlayerLayer *)layer;
        CGRect box = [playerLayer convertRect:playerLayer.bounds toLayer:nil];
        if (box.size.width > screen.width * 0.60 && box.size.height > screen.height * 0.38) {
            if (fullscreen) *fullscreen = YES;
            if (playerLayer.player) found = playerLayer.player;
        }
    }
    for (CALayer *sub in layer.sublayers) {
        BOOL subFull = NO;
        AVPlayer *player = BDSSwipeFindPlayer(sub, screen, &subFull, depth + 1);
        if (subFull && fullscreen) *fullscreen = YES;
        if (player && (!found || (found.rate < 0.05 && player.rate > 0.05))) found = player;
    }
    return found;
}

static BOOL BDSSwipeCloseControl(UIButton *button, UIWindow *window, BOOL *namedOut) {
    NSString *title = button.currentTitle ?: @"";
    NSString *acc = button.accessibilityLabel ?: @"";
    if ([title containsString:@"详情"] || [title containsString:@"观看"] || [title containsString:@"重播"] ||
        [title containsString:@"关注"] || [title containsString:@"点赞"] || [title containsString:@"选集"] ||
        [title containsString:@"金币"] || [acc containsString:@"金币"] || [acc containsString:@"奖励"]) return NO;
    if (title.length && [[title stringByTrimmingCharactersInSet:NSCharacterSet.decimalDigitCharacterSet] length] == 0) return NO;
    CGRect box = [button convertRect:button.bounds toView:window];
    if (box.size.width < 16 || box.size.height < 16 || box.size.width > 72 || box.size.height > 72) return NO;
    BOOL named = [acc containsString:@"关闭"] || [acc localizedCaseInsensitiveContainsString:@"close"] ||
                 [title isEqualToString:@"×"] || [title isEqualToString:@"✕"] || [title isEqualToString:@"关闭"];
    BOOL corner = CGRectGetMidX(box) > CGRectGetWidth(window.bounds) * 0.70 &&
                  CGRectGetMidY(box) < CGRectGetHeight(window.bounds) * 0.42;
    if (!named && !corner) return NO;
    if (namedOut) *namedOut = named;
    return YES;
}

static void BDSSwipeConsiderClose(BDSSwipeLook *look, UIButton *button, UIWindow *window) {
    BOOL named = NO;
    if (!BDSSwipeCloseControl(button, window, &named)) return;
    if (!look.closeButton || (named && !look.closeNamed)) {
        look.closeButton = button;
        look.closeNamed = named;
        return;
    }
    if (named != look.closeNamed) return;
    CGRect oldBox = [look.closeButton convertRect:look.closeButton.bounds toView:window];
    CGRect newBox = [button convertRect:button.bounds toView:window];
    if (CGRectGetMidY(newBox) < CGRectGetMidY(oldBox)) look.closeButton = button;
}

static BOOL BDSSwipeFeedBetter(UIScrollView *candidate, UIScrollView *current) {
    if (!current) return YES;
    CGFloat candidateArea = candidate.bounds.size.width * candidate.bounds.size.height;
    CGFloat currentArea = current.bounds.size.width * current.bounds.size.height;
    if (fabs(candidateArea - currentArea) > 2000) return candidateArea > currentArea;
    if (candidate.pagingEnabled != current.pagingEnabled) return candidate.pagingEnabled;
    NSInteger candidateItems = BDSSwipeItemCount(candidate);
    NSInteger currentItems = BDSSwipeItemCount(current);
    if (candidateItems != currentItems) return candidateItems > currentItems;
    return candidate.contentSize.height > current.contentSize.height;
}

static void BDSSwipeWalk(UIView *view, UIWindow *window, BDSSwipeLook *look, BOOL contentWindow, int depth) {
    if (!view || !look || depth > 128 || view.hidden) return;
    if (view.alpha < 0.04) {
        for (UIView *sub in view.subviews) BDSSwipeWalk(sub, window, look, contentWindow, depth + 1);
        return;
    }
    CGSize screen = window.bounds.size;
    if (depth == 0) {
        BOOL full = NO;
        AVPlayer *player = BDSSwipeFindPlayer(view.layer, screen, &full, 0);
        if (full) look.video = YES;
        if (player && (!look.player || (look.player.rate < 0.05 && player.rate > 0.05))) look.player = player;
    }
    NSString *name = NSStringFromClass(view.class);
    if ([name containsString:@"Player"] || [name containsString:@"Video"] || [name containsString:@"Playlet"]) {
        CGRect box = [view convertRect:view.bounds toView:nil];
        if (box.size.width > screen.width * 0.55 && box.size.height > screen.height * 0.35) look.video = YES;
    }
    if ([view isKindOfClass:WKWebView.class] && BDSSwipeOnScreen(view, window)) {
        CGRect box = [view convertRect:view.bounds toView:window];
        if (box.size.width > screen.width * 0.70 && box.size.height > screen.height * 0.55) look.web = YES;
    }
    if (contentWindow && [view isKindOfClass:UIScrollView.class] && ![view isKindOfClass:UITextView.class] &&
        !BDSSwipeInsideWeb(view) && BDSSwipeOnScreen(view, window)) {
        UIScrollView *scroll = (UIScrollView *)view;
        CGRect box = [scroll convertRect:scroll.bounds toView:window];
        BOOL big = box.size.width > screen.width * 0.70 && box.size.height > screen.height * 0.55;
        NSInteger items = BDSSwipeItemCount(scroll);
        BOOL vertical = scroll.bounds.size.height + 2 >= scroll.bounds.size.width;
        BOOL pages = scroll.pagingEnabled || items > 1 || scroll.contentSize.height > scroll.bounds.size.height + 20 ||
                     scroll.scrollEnabled || [scroll isKindOfClass:UICollectionView.class];
        if (big && vertical && pages && BDSSwipeFeedBetter(scroll, look.feed)) {
            look.feed = scroll;
        }
    }
    if ([view isKindOfClass:UIButton.class] && BDSSwipeOnScreen(view, window)) {
        BDSSwipeConsiderClose(look, (UIButton *)view, window);
    }
    if (BDSSwipeOnScreen(view, window)) {
        CGRect box = [view convertRect:view.bounds toView:window];
        BOOL right = CGRectGetMidX(box) > screen.width * 0.68;
        BOOL sideControl = right && box.size.width >= 24 && box.size.width <= 110 &&
                           box.size.height >= 24 && box.size.height <= 110 &&
                           CGRectGetMidY(box) > screen.height * 0.18 && CGRectGetMidY(box) < screen.height * 0.82;
        if (sideControl && ([view isKindOfClass:UIButton.class] || [view isKindOfClass:UIImageView.class] || [view isKindOfClass:UIControl.class])) {
            look.railMarks += 1;
            if (look.railMarks >= 3) look.rail = YES;
        }
        NSString *text = BDSSwipeViewText(view);
        if (text.length) {
            BOOL topBadge = text.length <= 8 && [text containsString:@"广告"] && CGRectGetMidY(box) < screen.height * 0.28;
            if (topBadge) look.ad = YES;
            if ([text containsString:@"立即观看"] || [text containsString:@"查看详情"]) look.ad = YES;
            if ([text containsString:@"点击重播"]) look.endedText = YES;
            if (right && ([text containsString:@"关注"] || [text containsString:@"点赞"])) look.rail = YES;
        }
    }
    for (UIView *sub in view.subviews) BDSSwipeWalk(sub, window, look, contentWindow, depth + 1);
}

static BOOL BDSSwipePlayerEnded(AVPlayer *player) {
    if (!player || player.rate > 0.05) return NO;
    AVPlayerItem *item = player.currentItem;
    if (!item) return NO;
    CMTime duration = item.duration;
    CMTime current = item.currentTime;
    if (!CMTIME_IS_NUMERIC(duration) || !CMTIME_IS_NUMERIC(current)) return NO;
    Float64 seconds = CMTimeGetSeconds(duration);
    if (seconds < 1.0) return NO;
    return CMTimeGetSeconds(current) >= seconds - 0.40;
}

static NSIndexPath *BDSSwipeCurrentItem(UICollectionView *collection) {
    NSArray<NSIndexPath *> *visible = [collection indexPathsForVisibleItems];
    if (!visible.count) return nil;
    CGPoint center = CGPointMake(CGRectGetMidX(collection.bounds), CGRectGetMidY(collection.bounds));
    NSIndexPath *best = nil;
    CGFloat bestDistance = CGFLOAT_MAX;
    for (NSIndexPath *indexPath in visible) {
        UICollectionViewLayoutAttributes *attr = [collection layoutAttributesForItemAtIndexPath:indexPath];
        if (!attr) continue;
        CGFloat dx = CGRectGetMidX(attr.frame) - center.x;
        CGFloat dy = CGRectGetMidY(attr.frame) - center.y;
        CGFloat distance = dx * dx + dy * dy;
        if (distance < bestDistance) {
            bestDistance = distance;
            best = indexPath;
        }
    }
    return best ?: visible.firstObject;
}

static BOOL BDSSwipeMoveFeed(UIScrollView *scroll, BOOL down) {
    if ([scroll isKindOfClass:UICollectionView.class]) {
        UICollectionView *collection = (UICollectionView *)scroll;
        NSIndexPath *current = BDSSwipeCurrentItem(collection);
        if (current) {
            NSInteger section = current.section;
            NSInteger item = current.item + (down ? -1 : 1);
            NSInteger sections = [collection numberOfSections];
            if (item < 0 && section > 0) {
                section -= 1;
                item = [collection numberOfItemsInSection:section] - 1;
            } else if (section >= 0 && section < sections && item >= [collection numberOfItemsInSection:section] && section + 1 < sections) {
                section += 1;
                item = 0;
            }
            if (section >= 0 && section < sections && item >= 0 && item < [collection numberOfItemsInSection:section]) {
                NSIndexPath *next = [NSIndexPath indexPathForItem:item inSection:section];
                if (![next isEqual:current]) {
                    [collection scrollToItemAtIndexPath:next atScrollPosition:UICollectionViewScrollPositionCenteredVertically animated:YES];
                    return YES;
                }
            }
        }
    }
    CGFloat page = scroll.bounds.size.height;
    if (page < 40) return NO;
    CGFloat minY = -scroll.adjustedContentInset.top;
    CGFloat maxY = MAX(minY, scroll.contentSize.height - page + scroll.adjustedContentInset.bottom);
    CGFloat y = scroll.contentOffset.y;
    CGFloat target = down ? y - page : y + page;
    if (target < minY) target = minY;
    if (target > maxY) target = maxY;
    if (fabs(target - y) < 8) return NO;
    [scroll setContentOffset:CGPointMake(scroll.contentOffset.x, target) animated:YES];
    return YES;
}

static void BDSSwipeCollectNav(UIViewController *controller, NSMutableArray<UINavigationController *> *navs, int depth) {
    if (!controller || depth > 10) return;
    if ([controller isKindOfClass:UIAlertController.class]) return;
    if ([controller isKindOfClass:UINavigationController.class]) [navs addObject:(UINavigationController *)controller];
    for (UIViewController *child in controller.childViewControllers) BDSSwipeCollectNav(child, navs, depth + 1);
    if (controller.presentedViewController) BDSSwipeCollectNav(controller.presentedViewController, navs, depth + 1);
}

static BOOL BDSSwipePop(void) {
    UIViewController *root = BDSSwipeContentWindow().rootViewController;
    NSMutableArray<UINavigationController *> *navs = [NSMutableArray array];
    BDSSwipeCollectNav(root, navs, 0);
    UINavigationController *best = nil;
    for (UINavigationController *nav in navs) {
        if (nav.viewControllers.count < 2) continue;
        UIView *view = nav.viewIfLoaded;
        if (!view || view.hidden || !view.window || !BDSSwipeShown(view)) continue;
        CGRect box = [view convertRect:view.bounds toView:view.window];
        if (box.size.width < view.window.bounds.size.width * 0.7 || box.size.height < view.window.bounds.size.height * 0.55) continue;
        if (!best || nav.viewControllers.count >= best.viewControllers.count) best = nav;
    }
    if (!best) return NO;
    UIViewController *before = best.topViewController;
    [best popViewControllerAnimated:YES];
    return best.topViewController != before;
}

static BOOL BDSSwipeShown(UIView *view) {
    for (UIView *item = view; item; item = item.superview) {
        if (item.hidden || item.alpha < 0.05) return NO;
    }
    return view.window != nil;
}

static UIView *BDSSwipeFindVideoLabel(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 40) return nil;
    if (BDSSwipeShown(view)) {
        NSString *text = [BDSSwipeViewText(view) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if ([text isEqualToString:@"视频"]) {
            CGRect box = [view convertRect:view.bounds toView:window];
            CGSize screen = window.bounds.size;
            if (CGRectGetMidY(box) > screen.height * 0.78 &&
                CGRectGetMidX(box) < screen.width * 0.48 &&
                box.size.width > 8 && box.size.width < 90 &&
                box.size.height > 8 && box.size.height < 56) {
                return view;
            }
        }
    }
    for (UIView *sub in view.subviews) {
        UIView *found = BDSSwipeFindVideoLabel(sub, window, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL BDSSwipeTapVideo(UIWindow *window) {
    if (!window) return NO;
    UIView *label = BDSSwipeFindVideoLabel(window, window, 0);
    UITabBar *bar = nil;
    for (UIView *view = label; view; view = view.superview) {
        if ([view isKindOfClass:UITabBar.class]) { bar = (UITabBar *)view; break; }
    }
    if (!bar) bar = BDSSwipeFindTabBar(window, 0);
    if (bar && BDSSwipeShown(bar)) {
        NSArray<UITabBarItem *> *items = bar.items;
        NSInteger index = NSNotFound;
        for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
            NSString *title = [items[i].title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if ([title isEqualToString:@"视频"]) { index = i; break; }
        }
        if (index != NSNotFound) {
            UIResponder *responder = bar;
            while (responder && ![responder isKindOfClass:UITabBarController.class]) responder = responder.nextResponder;
            if ([responder isKindOfClass:UITabBarController.class] && index < (NSInteger)((UITabBarController *)responder).viewControllers.count) {
                ((UITabBarController *)responder).selectedIndex = index;
                return YES;
            }
            if ([bar.delegate respondsToSelector:@selector(tabBar:didSelectItem:)]) {
                bar.selectedItem = items[index];
                [bar.delegate tabBar:bar didSelectItem:items[index]];
                return YES;
            }
        }
    }
    if (!label) return NO;
    CGRect box = [label convertRect:label.bounds toView:window];
    CGPoint point = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
    UIView *hit = [window hitTest:point withEvent:nil] ?: label;
    for (UIView *view = hit; view && view != window; view = view.superview) {
        if ([view isKindOfClass:UIControl.class]) {
            [(UIControl *)view sendActionsForControlEvents:UIControlEventTouchUpInside];
            return YES;
        }
    }
    return BDSSwipeTapPoint(hit, point);
}

static BOOL BDSSwipeSendTouch(UITouch *touch, UIView *view, CGPoint windowPoint, NSInteger phase, NSTimeInterval timestamp, BOOL resetPrevious) {
    if (!touch || !view.window) return NO;
    SEL setTimestamp = NSSelectorFromString(@"setTimestamp:");
    SEL setPhase = NSSelectorFromString(@"setPhase:");
    SEL setTapCount = NSSelectorFromString(@"setTapCount:");
    SEL setWindow = NSSelectorFromString(@"setWindow:");
    SEL setView = NSSelectorFromString(@"setView:");
    SEL setLoc = NSSelectorFromString(@"_setLocationInWindow:resetPrevious:");
    SEL touchesEvent = NSSelectorFromString(@"_touchesEvent");
    SEL clearTouches = NSSelectorFromString(@"_clearTouches");
    SEL addTouch = NSSelectorFromString(@"_addTouch:forDelayedDelivery:");
    UIApplication *app = UIApplication.sharedApplication;
    if (![touch respondsToSelector:setLoc] || ![app respondsToSelector:touchesEvent]) return NO;
    @try {
        ((void (*)(id, SEL, NSTimeInterval))objc_msgSend)(touch, setTimestamp, timestamp);
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(touch, setPhase, phase);
        ((void (*)(id, SEL, NSUInteger))objc_msgSend)(touch, setTapCount, 1);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setWindow, view.window);
        ((void (*)(id, SEL, id))objc_msgSend)(touch, setView, view);
        BOOL reset = resetPrevious;
        NSMethodSignature *sig = [touch methodSignatureForSelector:setLoc];
        if (!sig) return NO;
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
        [inv setSelector:setLoc];
        [inv setArgument:&windowPoint atIndex:2];
        [inv setArgument:&reset atIndex:3];
        [inv invokeWithTarget:touch];
        UIEvent *event = ((id (*)(id, SEL))objc_msgSend)(app, touchesEvent);
        if ([event respondsToSelector:clearTouches]) ((void (*)(id, SEL))objc_msgSend)(event, clearTouches);
        if ([event respondsToSelector:addTouch]) {
            BOOL delayed = NO;
            NSMethodSignature *asig = [event methodSignatureForSelector:addTouch];
            if (!asig) return NO;
            NSInvocation *ainv = [NSInvocation invocationWithMethodSignature:asig];
            [ainv setSelector:addTouch];
            [ainv setArgument:&touch atIndex:2];
            [ainv setArgument:&delayed atIndex:3];
            [ainv invokeWithTarget:event];
        }
        [app sendEvent:event];
        return YES;
    } @catch (NSException *exception) {
        (void)exception;
        return NO;
    }
}

static BOOL BDSSwipeTapPoint(UIView *view, CGPoint windowPoint) {
    UITouch *touch = [UITouch new];
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (!BDSSwipeSendTouch(touch, view, windowPoint, 0, now, YES)) return NO;
    return BDSSwipeSendTouch(touch, view, windowPoint, 3, now, NO);
}

static BOOL BDSSwipeFeedIsFront(UIScrollView *scroll) {
    UIWindow *window = scroll.window;
    if (!window) return NO;
    CGPoint mid = [scroll convertPoint:CGPointMake(CGRectGetMidX(scroll.bounds), CGRectGetMidY(scroll.bounds)) toView:window];
    if (!CGRectContainsPoint(window.bounds, mid)) return NO;
    UIView *hit = [window hitTest:mid withEvent:nil];
    for (UIView *view = hit; view; view = view.superview) {
        if (view == scroll) return YES;
    }
    return NO;
}

static BOOL BDSSwipeDrag(UIWindow *window, BOOL down) {
    if (!window) return NO;
    CGSize screen = window.bounds.size;
    if (screen.width < 40 || screen.height < 40) return NO;
    CGPoint start = CGPointMake(screen.width * 0.42, screen.height * (down ? 0.30 : 0.72));
    CGPoint end = CGPointMake(screen.width * 0.42, screen.height * (down ? 0.72 : 0.30));
    UIView *view = [window hitTest:start withEvent:nil] ?: window;
    if (view.window != window) view = window;
    UITouch *touch = [UITouch new];
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (!BDSSwipeSendTouch(touch, view, start, 0, now, YES)) return NO;
    NSInteger steps = 6;
    for (NSInteger i = 1; i <= steps; i++) {
        CGFloat part = (CGFloat)i / (CGFloat)steps;
        CGPoint point = CGPointMake(start.x + (end.x - start.x) * part, start.y + (end.y - start.y) * part);
        NSInteger phase = i == steps ? 3 : 1;
        if (!BDSSwipeSendTouch(touch, view, point, phase, now + 0.016 * i, NO)) return NO;
    }
    return YES;
}

static BOOL g_bdsSwipeHoldNoted = NO;
static BOOL g_bdsBackHoldNoted = NO;

static BOOL BDSIsActivityTimerView(UIView *view) {
    static Class timerClass;
    static Class buoyClass;
    static Class progressClass;
    static Class observeClass;
    static Protocol *timerProtocol;
    static Protocol *buoyProtocol;
    static BOOL ready = NO;
    if (!ready) {
        timerClass = NSClassFromString(@"BDPFlowVideoActivityTimerView");
        buoyClass = NSClassFromString(@"BDPTaskBuoyView");
        progressClass = NSClassFromString(@"BDPTaskProgressView");
        observeClass = NSClassFromString(@"BBALiteGrowthSystemPreventCheatUserActionObserveView");
        timerProtocol = NSProtocolFromString(@"BDPFlowVideoActivityTimerViewProtocol");
        buoyProtocol = NSProtocolFromString(@"BDPTaskBuoyViewProtocol");
        ready = YES;
    }
    if (timerClass && [view isKindOfClass:timerClass]) return YES;
    if (buoyClass && [view isKindOfClass:buoyClass]) return YES;
    if (progressClass && [view isKindOfClass:progressClass]) return YES;
    if (observeClass && [view isKindOfClass:observeClass]) return YES;
    if (timerProtocol && [view conformsToProtocol:timerProtocol]) return YES;
    if (buoyProtocol && [view conformsToProtocol:buoyProtocol]) return YES;
    for (Class cls = view.class; cls && cls != UIView.class; cls = class_getSuperclass(cls)) {
        NSString *name = NSStringFromClass(cls);
        if ([name containsString:@"BDPFlowVideoActivityTimerView"] ||
            [name containsString:@"BDPTaskBuoyView"] ||
            [name containsString:@"BDPTaskProgressView"] ||
            [name containsString:@"PreventCheatUserActionObserveView"]) return YES;
    }
    return NO;
}

static BOOL BDSSwipeGenericClass(NSString *name) {
    return [name isEqualToString:@"UIView"] || [name isEqualToString:@"UILabel"] ||
           [name isEqualToString:@"UIImageView"] || [name isEqualToString:@"CALayer"] ||
           [name isEqualToString:@"UIWindow"] || [name isEqualToString:@"BBAConsoleWindow"];
}

static void BDSSwipeCollectLayer(CALayer *layer, NSMutableArray<NSString *> *names) {
    for (int i = 0; layer && i < 6 && names.count < 4; i++, layer = layer.superlayer) {
        id delegate = layer.delegate;
        NSString *name = [delegate isKindOfClass:UIView.class] ? NSStringFromClass([delegate class]) : NSStringFromClass(layer.class);
        if (!name.length || BDSSwipeGenericClass(name) || [names containsObject:name]) continue;
        [names addObject:name];
    }
}

static NSString *BDSSwipeCornerClassName(void) {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        CGSize size = window.bounds.size;
        if (size.width < 20 || size.height < 20) continue;
        for (int row = 0; row < 4 && names.count < 4; row++) {
            for (int col = 0; col < 3 && names.count < 4; col++) {
                CGPoint point = CGPointMake(size.width * (0.78 + col * 0.07), size.height * (0.05 + row * 0.045));
                BDSSwipeCollectLayer([window.layer hitTest:point], names);
            }
        }
    }
    return names.count ? [names componentsJoinedByString:@" "] : @"无类";
}

static BOOL BDSSwipeCircleInView(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 96 || !BDSSwipeShown(view)) return NO;
    if (BDSIsActivityTimerView(view)) {
        CGRect box = [view convertRect:view.bounds toView:window];
        if (box.size.width > 1 && box.size.height > 1 && CGRectIntersectsRect(box, window.bounds)) return YES;
    }
    for (UIView *sub in view.subviews) {
        if (BDSSwipeCircleInView(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeLayerIsCircle(CALayer *layer) {
    for (int i = 0; layer && i < 8; i++, layer = layer.superlayer) {
        id delegate = layer.delegate;
        if ([delegate isKindOfClass:UIView.class] && BDSIsActivityTimerView((UIView *)delegate)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeRewardCircleVisible(void) {
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (BDSSwipeCircleInView(window, window, 0)) return YES;
        CGSize size = window.bounds.size;
        if (size.width < 20 || size.height < 20) continue;
        for (int row = 0; row < 4; row++) {
            for (int col = 0; col < 3; col++) {
                CGPoint point = CGPointMake(size.width * (0.78 + col * 0.07), size.height * (0.05 + row * 0.045));
                if (BDSSwipeLayerIsCircle([window.layer hitTest:point])) return YES;
            }
        }
    }
    return NO;
}

static NSString *BDSSwipeSelectedTabTitle(UIWindow *window) {
    UITabBar *bar = BDSSwipeFindTabBar(window, 0);
    if (!bar || !BDSSwipeShown(bar) || !bar.items.count) return nil;
    UIResponder *responder = bar;
    while (responder && ![responder isKindOfClass:UITabBarController.class]) responder = responder.nextResponder;
    NSInteger index = NSNotFound;
    if ([responder isKindOfClass:UITabBarController.class]) index = ((UITabBarController *)responder).selectedIndex;
    UITabBarItem *item = nil;
    if (index != NSNotFound && index >= 0 && index < (NSInteger)bar.items.count) item = bar.items[index];
    if (!item) item = bar.selectedItem;
    NSString *title = [item.title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (title.length) return title;
    if (index == 0) return @"百度";
    return nil;
}

static void BDSSwipeEnterVideoIfHome(uint64_t generation, int tries) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (generation != g_bdsSwipeGen || !g_bdsSwipeOn) return;
        if ((UIApplication.sharedApplication.applicationState != UIApplicationStateActive || BDSSwipePanelOpen()) && tries < 5) {
            BDSSwipeEnterVideoIfHome(generation, tries + 1);
            return;
        }
        if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || BDSSwipePanelOpen()) return;
        UIWindow *content = BDSSwipeContentWindow();
        if (!content) return;
        if (![BDSSwipeSelectedTabTitle(content) isEqualToString:@"百度"]) return;
        if (BDSSwipeTapVideo(content)) BDSSwipeNote(@"进入视频");
        else {
            g_bdsSwipeSkip++;
            BDSSwipeNote(@"跳过 没找到视频栏");
        }
    });
}

static UIScrollView *BDSSwipeBestList(UIView *view, UIWindow *window, UIScrollView *best, int depth) {
    if (!view || !window || depth > 128 || view.hidden || view.alpha < 0.04) return best;
    CGSize screen = window.bounds.size;
    if ([view isKindOfClass:UIScrollView.class] && ![view isKindOfClass:UITextView.class]) {
        UIScrollView *scroll = (UIScrollView *)view;
        CGRect box = [scroll convertRect:scroll.bounds toView:window];
        BOOL big = box.size.width > screen.width * 0.55 && box.size.height > screen.height * 0.55;
        BOOL vertical = scroll.bounds.size.height + 2 >= scroll.bounds.size.width;
        if (big && vertical && scroll.scrollEnabled) {
            NSInteger bestScore = best ? (best.pagingEnabled ? 4 : 0) + ([best isKindOfClass:UICollectionView.class] ? 2 : 0) : -1;
            NSInteger score = (scroll.pagingEnabled ? 4 : 0) + ([scroll isKindOfClass:UICollectionView.class] ? 2 : 0);
            if (scroll.contentSize.height - scroll.bounds.size.height > 20) score += 1;
            CGFloat bestArea = best ? best.bounds.size.width * best.bounds.size.height : 0;
            CGFloat area = scroll.bounds.size.width * scroll.bounds.size.height;
            if (!best || score > bestScore || (score == bestScore && area > bestArea)) best = scroll;
        }
    }
    for (UIView *sub in view.subviews) best = BDSSwipeBestList(sub, window, best, depth + 1);
    return best;
}

static void BDSSwipeSetPanState(UIPanGestureRecognizer *pan, UIGestureRecognizerState state) {
    SEL setState = NSSelectorFromString(@"setState:");
    if (pan && [pan respondsToSelector:setState]) {
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(pan, setState, (NSInteger)state);
    }
}

static BOOL BDSSwipeListMoved(UIScrollView *scroll, CGPoint before, NSIndexPath *beforeItem) {
    if (fabs(scroll.contentOffset.y - before.y) > 20) return YES;
    if (beforeItem && [scroll isKindOfClass:UICollectionView.class]) {
        NSIndexPath *now = BDSSwipeCurrentItem((UICollectionView *)scroll);
        if (now && ![now isEqual:beforeItem]) return YES;
    }
    return NO;
}

// 画面盖住列表时，假触摸落在画面上，列表收不到。这里直接把列表当成手指在拖。
static BOOL BDSSwipeDrive(UIScrollView *scroll, BOOL down) {
    if (!scroll || !scroll.window) return NO;
    CGPoint before = scroll.contentOffset;
    NSIndexPath *beforeItem = [scroll isKindOfClass:UICollectionView.class] ? BDSSwipeCurrentItem((UICollectionView *)scroll) : nil;
    CGFloat page = scroll.bounds.size.height;
    if (page < 40) return NO;
    CGPoint target = CGPointMake(before.x, before.y + (down ? -page : page));
    @try {
        UIPanGestureRecognizer *pan = scroll.panGestureRecognizer;
        if (pan) {
            [pan setTranslation:CGPointZero inView:scroll];
            BDSSwipeSetPanState(pan, UIGestureRecognizerStateBegan);
            [pan setTranslation:CGPointMake(0, down ? page * 0.72 : -page * 0.72) inView:scroll];
            BDSSwipeSetPanState(pan, UIGestureRecognizerStateChanged);
        }
        BOOL fed = BDSSwipeMoveFeed(scroll, down);
        if (!fed) {
            id delegate = scroll.delegate;
            if ([delegate respondsToSelector:@selector(scrollViewWillBeginDragging:)]) {
                [delegate scrollViewWillBeginDragging:scroll];
            }
            SEL endDrag = @selector(scrollViewWillEndDragging:withVelocity:targetContentOffset:);
            if ([delegate respondsToSelector:endDrag]) {
                NSMethodSignature *sig = [delegate methodSignatureForSelector:endDrag];
                NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
                UIScrollView *argScroll = scroll;
                CGPoint velocity = CGPointMake(0, down ? -1.4 : 1.4);
                CGPoint *targetPtr = &target;
                [inv setTarget:delegate];
                [inv setSelector:endDrag];
                [inv setArgument:&argScroll atIndex:2];
                [inv setArgument:&velocity atIndex:3];
                [inv setArgument:&targetPtr atIndex:4];
                [inv invoke];
            }
            CGFloat minY = -scroll.adjustedContentInset.top;
            CGFloat maxY = MAX(minY, scroll.contentSize.height - page + scroll.adjustedContentInset.bottom);
            CGFloat y = target.y;
            if (y < minY) y = minY;
            if (y > maxY) y = maxY;
            if (fabs(y - scroll.contentOffset.y) > 8) {
                [scroll setContentOffset:CGPointMake(scroll.contentOffset.x, y) animated:NO];
            }
            if ([delegate respondsToSelector:@selector(scrollViewDidScroll:)]) {
                [delegate scrollViewDidScroll:scroll];
            }
            SEL didEnd = @selector(scrollViewDidEndDragging:willDecelerate:);
            if ([delegate respondsToSelector:didEnd]) {
                BOOL decelerate = YES;
                NSMethodSignature *sig = [delegate methodSignatureForSelector:didEnd];
                NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
                UIScrollView *argScroll = scroll;
                [inv setTarget:delegate];
                [inv setSelector:didEnd];
                [inv setArgument:&argScroll atIndex:2];
                [inv setArgument:&decelerate atIndex:3];
                [inv invoke];
            }
            if ([delegate respondsToSelector:@selector(scrollViewDidEndDecelerating:)]) {
                [delegate scrollViewDidEndDecelerating:scroll];
            }
        }
        if (pan) BDSSwipeSetPanState(pan, UIGestureRecognizerStateEnded);
    } @catch (NSException *exception) {
        (void)exception;
    }
    return BDSSwipeListMoved(scroll, before, beforeItem);
}

static BOOL BDSSwipeDriveCustomPan(UIWindow *window, BOOL down) {
    if (!window) return NO;
    CGSize screen = window.bounds.size;
    CGPoint point = CGPointMake(screen.width * 0.40, screen.height * 0.55);
    UIView *hit = [window hitTest:point withEvent:nil];
    for (UIView *view = hit; view; view = view.superview) {
        if (view.bounds.size.height < screen.height * 0.55 || view.bounds.size.width < screen.width * 0.55) continue;
        for (UIGestureRecognizer *gesture in view.gestureRecognizers) {
            if (![gesture isKindOfClass:UIPanGestureRecognizer.class]) continue;
            if ([view isKindOfClass:UIScrollView.class] && gesture == ((UIScrollView *)view).panGestureRecognizer) continue;
            UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)gesture;
            @try {
                [pan setTranslation:CGPointZero inView:view];
                BDSSwipeSetPanState(pan, UIGestureRecognizerStateBegan);
                if (pan.state != UIGestureRecognizerStateBegan && pan.state != UIGestureRecognizerStateChanged) continue;
                CGFloat dy = down ? screen.height * 0.45 : -screen.height * 0.45;
                [pan setTranslation:CGPointMake(0, dy) inView:view];
                BDSSwipeSetPanState(pan, UIGestureRecognizerStateChanged);
                BDSSwipeSetPanState(pan, UIGestureRecognizerStateEnded);
                return YES;
            } @catch (NSException *exception) {
                (void)exception;
            }
        }
    }
    return NO;
}

static void BDSSwipeAct(BOOL back) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if (BDSSwipePanelOpen()) {
        g_bdsSwipeSkip++;
        BDSSwipeNote(@"跳过 面板开着");
        return;
    }
    @try {
        UIWindow *content = BDSSwipeContentWindow();
        if (!content) {
            g_bdsSwipeSkip++;
            BDSSwipeNote(@"跳过 没有页面");
            return;
        }
        if (back) {
            if (BDSSwipePop()) {
                g_bdsSwipeBack++;
                BDSSwipeNote(@"返回");
                BDSSwipeEnterVideoIfHome(g_bdsSwipeGen, 0);
            } else {
                g_bdsSwipeSkip++;
                BDSSwipeNote(@"跳过 没有系统返回");
            }
            return;
        }
        BOOL down = arc4random_uniform(100) < 5;
        UIScrollView *list = BDSSwipeBestList(content, content, nil, 0);
        BOOL moved = list && BDSSwipeDrive(list, down);
        if (!moved) moved = BDSSwipeDriveCustomPan(content, down);
        if (moved) {
            if (down) {
                g_bdsSwipeDown++;
                BDSSwipeNote(@"下滑");
            } else {
                g_bdsSwipeUp++;
                BDSSwipeNote(@"上滑");
            }
        } else {
            g_bdsSwipeSkip++;
            BDSSwipeNote(list ? @"跳过 列表没动" : @"跳过 没有列表");
        }
    } @catch (NSException *exception) {
        (void)exception;
        g_bdsSwipeSkip++;
        BDSSwipeNote(@"跳过 页面读取失败");
    }
}

static BOOL BDSAdPresentWord(NSString *text) {
    if (!text.length || text.length > 12) return NO;
    NSString *word = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([word isEqualToString:@"广告"]) return YES;
    return [word containsString:@"立即下载"] || [word containsString:@"查看详情"] ||
           [word containsString:@"立即观看"] || [word containsString:@"了解更多"] ||
           [word containsString:@"点击重播"];
}

static BOOL BDSAdOnScreen(UIView *view, UIWindow *window) {
    if (!view || !window || view.hidden || !view.window) return NO;
    CGRect box = [view convertRect:view.bounds toView:window];
    return box.size.width >= 4 && box.size.height >= 4 && CGRectIntersectsRect(box, window.bounds);
}

static BOOL BDSFindAdPresent(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return NO;
    if (BDSAdOnScreen(view, window) &&
        (BDSAdPresentWord(BDSSwipeViewText(view)) || BDSAdPresentWord(view.accessibilityLabel))) return YES;
    for (UIView *sub in view.subviews) {
        if (BDSFindAdPresent(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSPopupCloseWord(NSString *text) {
    if (!text.length) return NO;
    NSString *word = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!word.length || word.length > 2) return NO;
    if ([word isEqualToString:@"关闭"]) return YES;
    if ([word isEqualToString:@"×"] || [word isEqualToString:@"✕"] || [word isEqualToString:@"✖"] ||
        [word isEqualToString:@"✗"] || [word isEqualToString:@"✘"]) return YES;
    return [word caseInsensitiveCompare:@"x"] == NSOrderedSame;
}

static UIView *BDSFindPopupClose(UIView *view, UIWindow *window, int depth, UIView *best) {
    if (!view || !window || depth > 128 || view.hidden) return best;
    NSString *text = BDSSwipeViewText(view);
    NSString *className = NSStringFromClass(view.class);
    BOOL namedClass = [className containsString:@"AdCloseButton"] || [className containsString:@"CommonAdClose"];
    BOOL word = BDSPopupCloseWord(text) || BDSPopupCloseWord(view.accessibilityLabel) || namedClass;
    if (word) {
        CGRect box = [view convertRect:view.bounds toView:window];
        CGFloat limit = namedClass ? 120 : 72;
        BOOL sizeOk = box.size.width >= 12 && box.size.width <= limit && box.size.height >= 12 && box.size.height <= limit;
        if (sizeOk && CGRectIntersectsRect(box, window.bounds)) {
            if (!best) {
                best = view;
            } else {
                CGRect old = [best convertRect:best.bounds toView:window];
                BOOL symbol = BDSPopupCloseWord(text) && ![text containsString:@"关闭"];
                BOOL oldSymbol = BDSPopupCloseWord(BDSSwipeViewText(best)) && ![BDSSwipeViewText(best) containsString:@"关闭"];
                CGFloat area = box.size.width * box.size.height;
                CGFloat oldArea = old.size.width * old.size.height;
                if ((symbol && !oldSymbol) || (symbol == oldSymbol && area < oldArea)) best = view;
            }
        }
    }
    for (UIView *sub in view.subviews) best = BDSFindPopupClose(sub, window, depth + 1, best);
    return best;
}

static UIView *BDSFindAdBadge(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return nil;
    NSString *word = [BDSSwipeViewText(view) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([word isEqualToString:@"广告"]) {
        CGRect box = [view convertRect:view.bounds toView:window];
        if (CGRectGetMinY(box) < window.bounds.size.height * 0.22 &&
            box.size.width >= 8 && box.size.width <= 80 &&
            box.size.height >= 8 && box.size.height <= 44) return view;
    }
    for (UIView *sub in view.subviews) {
        UIView *found = BDSFindAdBadge(sub, window, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL BDSAdRefuseText(NSString *text) {
    return [text containsString:@"下载"] || [text containsString:@"重播"] || [text containsString:@"详情"] ||
           [text containsString:@"分享"] || [text containsString:@"了解"] || [text containsString:@"查看"] ||
           [text containsString:@"收藏"];
}

static void BDSCollectCloseBeside(UIView *view, UIView *badge, UIWindow *window, CGRect badgeBox, UIView **best, CGFloat *bestDx, int depth) {
    if (!view || view == badge || !best || !bestDx || depth > 8 || view.hidden) return;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (!BDSAdRefuseText(text) && ![text isEqualToString:@"广告"]) {
        CGRect box = [view convertRect:view.bounds toView:window];
        BOOL sizeOk = box.size.width >= 10 && box.size.width <= 64 && box.size.height >= 10 && box.size.height <= 64;
        BOOL beside = CGRectGetMidX(box) >= CGRectGetMaxX(badgeBox) - 6 &&
                      CGRectGetMidX(box) <= CGRectGetMaxX(badgeBox) + 72 &&
                      fabs(CGRectGetMidY(box) - CGRectGetMidY(badgeBox)) <= 30;
        if (sizeOk && beside) {
            CGFloat dx = CGRectGetMidX(box) - CGRectGetMaxX(badgeBox);
            if (dx < *bestDx) {
                *bestDx = dx;
                *best = view;
            }
        }
    }
    for (UIView *sub in view.subviews) BDSCollectCloseBeside(sub, badge, window, badgeBox, best, bestDx, depth + 1);
}

static UIView *BDSCloseBesideBadge(UIView *badge, UIWindow *window) {
    CGRect badgeBox = [badge convertRect:badge.bounds toView:window];
    UIView *best = nil;
    CGFloat bestDx = CGFLOAT_MAX;
    UIView *parent = badge.superview;
    for (int level = 0; level < 3 && parent; level++, parent = parent.superview) {
        for (UIView *sub in parent.subviews) {
            if (sub == badge || [badge isDescendantOfView:sub]) continue;
            BDSCollectCloseBeside(sub, badge, window, badgeBox, &best, &bestDx, 0);
        }
        if (best) break;
    }
    return best;
}

static BOOL BDSFindAdCountdown(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return NO;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (BDSAdOnScreen(view, window) && text.length && text.length <= 80 && [text containsString:@"完成解锁"]) return YES;
    for (UIView *sub in view.subviews) {
        if (BDSFindAdCountdown(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeAdPageVisible(void) {
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (BDSFindAdCountdown(window, window, 0) || BDSFindAdPresent(window, window, 0)) return YES;
    }
    return NO;
}

static BOOL BDSFindAdFinished(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return NO;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (BDSAdOnScreen(view, window) && text.length && text.length <= 24) {
        NSString *word = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if ([word containsString:@"点击重播"] || [word containsString:@"已解锁付费章节"]) return YES;
    }
    for (UIView *sub in view.subviews) {
        if (BDSFindAdFinished(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static void BDSSwipeCloseFinishedAd(void) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || BDSSwipePanelOpen()) return;
    @try {
        UIView *found = nil;
        UIWindow *host = nil;
        for (UIWindow *window in BDSSwipeVisibleWindows()) {
            UIView *candidate = BDSFindPopupClose(window, window, 0, nil);
            if (!candidate) continue;
            if (!found) {
                found = candidate;
                host = window;
                continue;
            }
            CGRect box = [candidate convertRect:candidate.bounds toView:window];
            CGRect old = [found convertRect:found.bounds toView:host];
            if (box.size.width * box.size.height < old.size.width * old.size.height) {
                found = candidate;
                host = window;
            }
        }
        if (!found) {
            for (UIWindow *window in BDSSwipeVisibleWindows()) {
                UIView *badge = BDSFindAdBadge(window, window, 0);
                UIView *beside = badge ? BDSCloseBesideBadge(badge, window) : nil;
                if (!beside) continue;
                found = beside;
                host = window;
                break;
            }
        }
        BOOL adHere = NO;
        BOOL finished = NO;
        BOOL countdown = NO;
        for (UIWindow *window in BDSSwipeVisibleWindows()) {
            if (BDSFindAdPresent(window, window, 0)) adHere = YES;
            if (BDSFindAdFinished(window, window, 0)) finished = YES;
            if (BDSFindAdCountdown(window, window, 0)) countdown = YES;
        }
        if (countdown && !finished) {
            g_bdsAdSawPlaying = YES;
            return;
        }
        BOOL firstSight = !g_bdsAdSawPlaying;
        g_bdsAdSawPlaying = adHere;
        if (!adHere || !found || !host || (firstSight && !finished)) return;
        NSTimeInterval now = NSDate.date.timeIntervalSince1970;
        if (now - g_bdsAdCloseAt < 3) return;
        CGRect box = [found convertRect:found.bounds toView:host];
        CGPoint point = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
        UIView *hit = [host hitTest:point withEvent:nil] ?: found;
        NSString *hitText = BDSSwipeViewText(hit) ?: hit.accessibilityLabel ?: @"";
        if (BDSAdRefuseText(hitText)) return;
        CGRect hitBox = [hit convertRect:hit.bounds toView:host];
        UIView *target = (hitBox.size.width <= 72 && hitBox.size.height <= 72) ? hit : found;
        if ([target isKindOfClass:UIControl.class]) {
            [(UIControl *)target sendActionsForControlEvents:UIControlEventTouchUpInside];
        }
        BDSSwipeTapPoint(target, point);
        g_bdsAdCloseAt = now;
        g_bdsSwipeClose++;
        BDSAdNote(@"关闭弹窗=广告关闭");
    } @catch (NSException *exception) {
        (void)exception;
    }
}

static UIView *BDSFindUnlockTitle(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return nil;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (BDSAdOnScreen(view, window) && text.length && text.length <= 40 && [text containsString:@"已解锁付费章节"]) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = BDSFindUnlockTitle(sub, window, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL BDSUnlockSkipText(NSString *text) {
    if (BDSAdRefuseText(text)) return YES;
    return [text isEqualToString:@"是"] || [text isEqualToString:@"不是"] ||
           [text containsString:@"已解锁"] || [text containsString:@"顾问"] ||
           [text containsString:@"细胞"] || [text containsString:@"服务"];
}

static void BDSCollectUnlockChevron(UIView *view, UIWindow *window, CGRect titleBox, UIView **best, CGFloat *bestX, int depth) {
    if (!view || !window || !best || !bestX || depth > 12 || view.hidden) return;
    if (![view isKindOfClass:UITextField.class] && ![view isKindOfClass:UITextView.class]) {
        NSString *text = BDSSwipeViewText(view);
        if (!text.length) text = view.accessibilityLabel ?: @"";
        if (!BDSUnlockSkipText(text)) {
            CGRect box = [view convertRect:view.bounds toView:window];
            BOOL small = box.size.width >= 12 && box.size.width <= 56 && box.size.height >= 12 && box.size.height <= 56;
            BOOL row = fabs(CGRectGetMidY(box) - CGRectGetMidY(titleBox)) <= 28;
            BOOL right = CGRectGetMidX(box) > CGRectGetMaxX(titleBox) + 8;
            BOOL top = CGRectGetMidY(box) < window.bounds.size.height * 0.22;
            if (small && row && right && top && CGRectIntersectsRect(box, window.bounds) && CGRectGetMidX(box) > *bestX) {
                *bestX = CGRectGetMidX(box);
                *best = view;
            }
        }
    }
    for (UIView *sub in view.subviews) BDSCollectUnlockChevron(sub, window, titleBox, best, bestX, depth + 1);
}

static UIView *BDSFindUnlockChevron(UIWindow *window, UIView *title) {
    if (!window || !title) return nil;
    CGRect titleBox = [title convertRect:title.bounds toView:window];
    UIView *best = nil;
    CGFloat bestX = -1;
    UIView *parent = title.superview;
    for (int level = 0; level < 6 && parent; level++, parent = parent.superview) {
        BDSCollectUnlockChevron(parent, window, titleBox, &best, &bestX, 0);
        if (best) break;
    }
    return best;
}

static void BDSCollectBottomBack(UIView *view, UIWindow *window, UIView **best, CGFloat *bestX, int depth) {
    if (!view || !window || !best || !bestX || depth > 128 || view.hidden) return;
    if (![view isKindOfClass:UITextField.class] && ![view isKindOfClass:UITextView.class]) {
        NSString *text = BDSSwipeViewText(view);
        if (!text.length) text = view.accessibilityLabel ?: @"";
        CGRect box = [view convertRect:view.bounds toView:window];
        BOOL named = [text isEqualToString:@"返回"] || [text isEqualToString:@"<"] || [text isEqualToString:@"‹"] ||
                     [text isEqualToString:@"＜"] || [text isEqualToString:@"〈"];
        BOOL small = box.size.width >= 16 && box.size.width <= 64 && box.size.height >= 16 && box.size.height <= 64;
        BOOL zone = CGRectGetMidX(box) < window.bounds.size.width * 0.22 &&
                    CGRectGetMidY(box) > window.bounds.size.height * 0.72;
        BOOL plain = text.length <= 2 && !BDSUnlockSkipText(text);
        if (small && CGRectIntersectsRect(box, window.bounds) && ((named && CGRectGetMidY(box) > window.bounds.size.height * 0.45) || (zone && plain))) {
            if (!*best || CGRectGetMidX(box) < *bestX) {
                *bestX = CGRectGetMidX(box);
                *best = view;
            }
        }
    }
    for (UIView *sub in view.subviews) BDSCollectBottomBack(sub, window, best, bestX, depth + 1);
}

static BOOL BDSSwipeTapChosen(UIView *target, UIWindow *host) {
    if (!target || !host) return NO;
    CGRect box = [target convertRect:target.bounds toView:host];
    CGPoint point = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
    UIView *hit = [host hitTest:point withEvent:nil] ?: target;
    NSString *hitText = BDSSwipeViewText(hit) ?: hit.accessibilityLabel ?: @"";
    if (BDSUnlockSkipText(hitText)) return NO;
    if ([target isKindOfClass:UIControl.class]) {
        [(UIControl *)target sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    BDSSwipeTapPoint(target, point);
    return YES;
}

static void BDSSwipeCloseUnlockChapter(void) {
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || BDSSwipePanelOpen()) return;
    @try {
        UIView *title = nil;
        UIWindow *host = nil;
        for (UIWindow *window in BDSSwipeVisibleWindows()) {
            UIView *found = BDSFindUnlockTitle(window, window, 0);
            if (!found) continue;
            title = found;
            host = window;
            break;
        }
        if (!title || !host) return;
        if (BDSFindPopupClose(host, host, 0, nil)) return;
        BOOL countdown = NO;
        for (UIWindow *window in BDSSwipeVisibleWindows()) {
            if (BDSFindAdCountdown(window, window, 0)) { countdown = YES; break; }
        }
        if (countdown) return;
        NSTimeInterval now = NSDate.date.timeIntervalSince1970;
        if (now - g_bdsAdCloseAt < 3) return;
        UIView *chevron = BDSFindUnlockChevron(host, title);
        NSString *note = @"关闭弹窗=解锁章节倒三角";
        UIView *target = chevron;
        if (!target) {
            UIView *back = nil;
            CGFloat backX = CGFLOAT_MAX;
            BDSCollectBottomBack(host, host, &back, &backX, 0);
            target = back;
            note = @"关闭弹窗=解锁章节返回";
        }
        if (target) {
            if (!BDSSwipeTapChosen(target, host)) return;
        } else if (!BDSSwipePop()) {
            return;
        } else {
            note = @"关闭弹窗=解锁章节系统返回";
        }
        g_bdsAdCloseAt = now;
        g_bdsUnlockClose++;
        BDSUnlockNote(note);
    } @catch (NSException *exception) {
        (void)exception;
    }
}

static NSString *BDSViewWord(UIView *view) {
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (!text.length || text.length > 24) return nil;
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static UIView *BDSFindExactWord(UIView *view, UIWindow *window, NSString *want, int depth) {
    if (!view || !window || !want.length || depth > 128 || view.hidden) return nil;
    NSString *word = BDSViewWord(view);
    if (word && [word isEqualToString:want] && BDSAdOnScreen(view, window)) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = BDSFindExactWord(sub, window, want, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL BDSFindRewardTitle(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return NO;
    NSString *word = BDSViewWord(view);
    if (word && [word containsString:@"连续看视频奖励"] && BDSAdOnScreen(view, window)) return YES;
    for (UIView *sub in view.subviews) {
        if (BDSFindRewardTitle(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeRewardCardUp(void) {
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (BDSFindRewardTitle(window, window, 0) && BDSFindExactWord(window, window, @"立即领取", 0)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeClaimReward(void) {
    UIView *button = nil;
    UIWindow *host = nil;
    BOOL title = NO;
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (!title && BDSFindRewardTitle(window, window, 0)) title = YES;
        if (!button) {
            UIView *found = BDSFindExactWord(window, window, @"立即领取", 0);
            if (found) {
                button = found;
                host = window;
            }
        }
    }
    if (!title || !button || !host) {
        g_bdsClaimSeenNoted = NO;
        g_bdsClaimHoldNoted = NO;
        return NO;
    }
    if (!g_bdsClaimSeenNoted) {
        g_bdsClaimSeenNoted = YES;
        BDSClaimNote(@"看到 立即领取");
    }
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    if (now - g_bdsClaimAt < 3) return YES;
    UIView *target = button;
    for (UIView *item = button; item && item != host; item = item.superview) {
        if ([item isKindOfClass:UIControl.class]) {
            target = item;
            break;
        }
    }
    CGRect box = [target convertRect:target.bounds toView:host];
    CGPoint point = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
    if ([target isKindOfClass:UIControl.class]) {
        [(UIControl *)target sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    BDSSwipeTapPoint(target, point);
    g_bdsClaimAt = now;
    g_bdsClaim++;
    BDSClaimNote(@"领取");
    return YES;
}

static BOOL BDSRightRailWord(UIView *view, UIWindow *window, NSString *word) {
    if (!BDSAdOnScreen(view, window) || !word.length) return NO;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (!text.length || text.length > 8 || ![text containsString:word]) return NO;
    CGRect box = [view convertRect:view.bounds toView:window];
    CGSize screen = window.bounds.size;
    return CGRectGetMidX(box) > screen.width * 0.62 &&
           CGRectGetMidY(box) > screen.height * 0.12 &&
           CGRectGetMidY(box) < screen.height * 0.88;
}

typedef struct {
    BOOL follow;
    BOOL likeWord;
    BOOL hasFollowBox;
    CGRect followBox;
} BDSRailHit;

static void BDSScanRail(UIView *view, UIWindow *window, int depth, BDSRailHit *hit) {
    if (!view || !window || !hit || depth > 128 || view.hidden) return;
    if (BDSRightRailWord(view, window, @"关注")) {
        hit->follow = YES;
        CGRect box = [view convertRect:view.bounds toView:window];
        if (!hit->hasFollowBox || box.size.width * box.size.height < CGRectGetWidth(hit->followBox) * CGRectGetHeight(hit->followBox)) {
            hit->followBox = box;
            hit->hasFollowBox = YES;
        }
    }
    if (BDSRightRailWord(view, window, @"点赞")) hit->likeWord = YES;
    if (hit->follow && hit->likeWord) return;
    for (UIView *sub in view.subviews) BDSScanRail(sub, window, depth + 1, hit);
}

static void BDSCollectLikeClass(CALayer *layer, NSMutableArray<NSString *> *names) {
    for (int i = 0; layer && i < 6 && names.count < 4; i++, layer = layer.superlayer) {
        id delegate = layer.delegate;
        NSString *name = [delegate isKindOfClass:UIView.class] ? NSStringFromClass([delegate class]) : NSStringFromClass(layer.class);
        if (!name.length || [names containsObject:name]) continue;
        if ([name isEqualToString:@"UIView"] || [name isEqualToString:@"CALayer"] ||
            [name isEqualToString:@"UIWindow"] || [name isEqualToString:@"BBAConsoleWindow"]) continue;
        [names addObject:name];
    }
}

static BOOL BDSFindPaySheet(UIView *view, UIWindow *window, int depth) {
    if (!view || !window || depth > 128 || view.hidden) return NO;
    NSString *text = BDSSwipeViewText(view);
    if (!text.length) text = view.accessibilityLabel;
    if (BDSAdOnScreen(view, window) && text.length && text.length <= 48 &&
        ([text containsString:@"立即支付"] || [text containsString:@"剩余支付时间"])) return YES;
    for (UIView *sub in view.subviews) {
        if (BDSFindPaySheet(sub, window, depth + 1)) return YES;
    }
    return NO;
}

static BOOL BDSSwipePaySheetVisible(void) {
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (BDSFindPaySheet(window, window, 0)) return YES;
    }
    return NO;
}

static BOOL BDSSwipeShouldSwipe(void) {
    UIWindow *content = BDSSwipeContentWindow();
    NSString *tab = [BDSSwipeSelectedTabTitle(content) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([tab isEqualToString:@"视频"]) return YES;
    if (BDSSwipeAdPageVisible()) return YES;
    if (BDSFindAdFinished(content, content, 0)) return YES;
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        if (BDSFindAdFinished(window, window, 0)) return YES;
    }
    return NO;
}

static void BDSCollectHitClass(UIView *view, NSMutableArray<NSString *> *names) {
    for (UIView *item = view; item && names.count < 4; item = item.superview) {
        if ([item isKindOfClass:UIWindow.class]) break;
        NSString *name = NSStringFromClass(item.class);
        if (!name.length || [names containsObject:name]) continue;
        if ([name isEqualToString:@"UIView"] || [name isEqualToString:@"UIWindow"] || [name isEqualToString:@"BBAConsoleWindow"]) continue;
        [names addObject:name];
    }
}

static NSString *BDSSwipeLikeClassName(void) {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    BOOL sawFollow = NO;
    for (UIWindow *window in BDSSwipeVisibleWindows()) {
        BDSRailHit hit = {0};
        BDSScanRail(window, window, 0, &hit);
        if (hit.follow) sawFollow = YES;
        CGSize size = window.bounds.size;
        if (size.width < 20 || size.height < 20) continue;
        CGFloat xs[3] = {0.84, 0.90, 0.96};
        for (int col = 0; col < 3 && names.count < 4; col++) {
            for (int row = 0; row < 6 && names.count < 4; row++) {
                CGPoint point = CGPointMake(size.width * xs[col], size.height * (0.34 + row * 0.07));
                if (!CGRectContainsPoint(window.bounds, point)) continue;
                BDSCollectHitClass([window hitTest:point withEvent:nil], names);
                BDSCollectLikeClass([window.layer hitTest:point], names);
            }
        }
    }
    if (names.count) return [names componentsJoinedByString:@" "];
    return sawFollow ? @"读到关注 无类" : @"没读到关注";
}

static void BDSSwipeTick(uint64_t generation) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (generation != g_bdsSwipeGen || !g_bdsSwipeOn) return;
        BOOL active = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
        if (active && !BDSSwipePanelOpen()) {
            BOOL reward = BDSSwipeRewardCardUp();
            if (g_bdsTapOn) {
                BDSSwipeCloseFinishedAd();
                BDSSwipeCloseUnlockChapter();
                if (reward) BDSSwipeClaimReward();
            }
            BOOL pay = BDSSwipePaySheetVisible();
            if (pay && g_bdsBackOn) {
                static NSTimeInterval payAt = 0;
                NSTimeInterval payNow = NSDate.date.timeIntervalSince1970;
                if (payNow - payAt >= 3) {
                    payAt = payNow;
                    BDSSwipeAct(YES);
                }
            }
            NSTimeInterval now = NSDate.date.timeIntervalSince1970;
            BOOL adPage = BDSSwipeAdPageVisible() || BDSFindAdFinished(BDSSwipeContentWindow(), BDSSwipeContentWindow(), 0);
            for (UIWindow *window in BDSSwipeVisibleWindows()) {
                if (BDSFindAdFinished(window, window, 0)) { adPage = YES; break; }
            }
            if (adPage && !g_bdsAdSeenNoted) {
                g_bdsAdSeenNoted = YES;
                BDSAdNote(@"看到广告");
            } else if (!adPage) {
                g_bdsAdSeenNoted = NO;
            }
            if (g_bdsMoveOn && g_bdsSwipeDue > 0 && now >= g_bdsSwipeDue) {
                if (reward) {
                    if (!g_bdsClaimHoldNoted) {
                        g_bdsClaimHoldNoted = YES;
                        BDSClaimNote(@"暂停 等领取");
                    }
                } else if (pay) {
                    g_bdsSwipeHoldNoted = YES;
                } else {
                    g_bdsSwipeHoldNoted = NO;
                    BDSSwipeAct(NO);
                    g_bdsSwipeDue = NSDate.date.timeIntervalSince1970 + BDSSwipeDelay(BDSSwipeLo(), BDSSwipeHi());
                }
            }
            if (g_bdsBackOn && generation == g_bdsSwipeGen && g_bdsBackDue > 0 && NSDate.date.timeIntervalSince1970 >= g_bdsBackDue) {
                if (reward || pay) {
                    g_bdsClaimHoldNoted = YES;
                } else {
                    g_bdsBackHoldNoted = NO;
                    BDSSwipeAct(YES);
                    g_bdsBackDue = NSDate.date.timeIntervalSince1970 + BDSSwipeDelay(BDSSwipeBackLo(), BDSSwipeBackHi());
                }
            }
        }
        if (generation == g_bdsSwipeGen && g_bdsSwipeOn) BDSSwipeTick(generation);
    });
}

static void BDSSwipeArm(uint64_t generation) {
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    g_bdsSwipeDue = g_bdsMoveOn ? now + BDSSwipeDelay(BDSSwipeLo(), BDSSwipeHi()) : 0;
    g_bdsBackDue = g_bdsBackOn ? now + BDSSwipeDelay(BDSSwipeBackLo(), BDSSwipeBackHi()) : 0;
    BDSSwipeTick(generation);
}

static void BDSSwipeSetMove(BOOL on) {
    g_bdsMoveOn = on;
    if (!g_bdsSwipeOn) return;
    g_bdsSwipeDue = on ? NSDate.date.timeIntervalSince1970 + BDSSwipeDelay(BDSSwipeLo(), BDSSwipeHi()) : 0;
}
static void BDSSwipeSetBack(BOOL on) {
    g_bdsBackOn = on;
    if (!g_bdsSwipeOn) return;
    g_bdsBackDue = on ? NSDate.date.timeIntervalSince1970 + BDSSwipeDelay(BDSSwipeBackLo(), BDSSwipeBackHi()) : 0;
}
static void BDSSwipeSetTap(BOOL on) {
    g_bdsTapOn = on;
}

static void BDSSwipeSetEnabled(BOOL on) {
    g_bdsSwipeOn = on;
    g_bdsSwipeGen++;
    if (!on) {
        BDSSwipeNote(@"已关闭");
        return;
    }
    BDSSwipeNote(@"已打开");
    BDSSwipeArm(g_bdsSwipeGen);
}

static void BDSSwipeArmIfEnabled(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!g_bdsSwipeOn) return;
        g_bdsSwipeGen++;
        BDSSwipeNote(@"已打开");
        BDSSwipeArm(g_bdsSwipeGen);
    });
}

// 先抽段：192.168 占一半，10 和 172.16–31 各占四分之一。段里再均匀抽一个地址。主机号 1–254。
// 同一个容器抽一次就固定，下次总一键再换。
static NSString *BDSRandomPrivateIPv4(void) {
    const uint32_t n10 = 256u * 256u * 254u;
    const uint32_t n172 = 16u * 256u * 254u;
    const uint32_t n192 = 256u * 254u;
    uint32_t band = arc4random_uniform(4u);
    uint32_t pick;
    unsigned a, b, c, d;
    if (band == 0) {
        pick = arc4random_uniform(n10);
        a = 10;
        b = pick / (256u * 254u);
        uint32_t rem = pick % (256u * 254u);
        c = rem / 254u;
        d = (rem % 254u) + 1u;
    } else if (band == 1) {
        pick = arc4random_uniform(n172);
        a = 172;
        b = 16u + pick / (256u * 254u);
        uint32_t rem = pick % (256u * 254u);
        c = rem / 254u;
        d = (rem % 254u) + 1u;
    } else {
        pick = arc4random_uniform(n192);
        a = 192;
        b = 168;
        c = pick / 254u;
        d = (pick % 254u) + 1u;
    }
    return [NSString stringWithFormat:@"%u.%u.%u.%u", a, b, c, d];
}

@implementation BDSUIController

+ (instancetype)shared {
    static BDSUIController *controller;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ controller = [BDSUIController new]; });
    return controller;
}

- (void)attachButton {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *overlay = BDSFloatingOverlayWindow();
        if (!overlay) return;
        UIView *container = overlay.rootViewController.view;
        UIButton *button = objc_getAssociatedObject(overlay, BDSButtonKey);
        if (!button) {
            BOOL leftSide = [cfgStr(@"floatingButtonSide", @"right") isEqualToString:@"left"];
            CGFloat containerWidth = CGRectGetWidth(overlay.bounds);
            CGFloat containerHeight = CGRectGetHeight(overlay.bounds);
            CGFloat centerY = containerHeight * ((CGFloat)cfgInt(@"floatingButtonYPermille", 520) / 1000.0);
            centerY = MIN(MAX(centerY, BDSButtonFullSize / 2.0 + 44.0),
                          containerHeight - BDSButtonFullSize / 2.0 - 20.0);
            CGFloat x = leftSide ? 4.0 : containerWidth - BDSButtonFullSize - 4.0;
            button = [UIButton buttonWithType:UIButtonTypeSystem];
            button.frame = CGRectMake(x, centerY - BDSButtonFullSize / 2.0,
                                      BDSButtonFullSize, BDSButtonFullSize);
            button.autoresizingMask = (leftSide ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin) |
                                      UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
            button.backgroundColor = [UIColor colorWithRed:0.92 green:0.12 blue:0.14 alpha:0.90];
            button.layer.cornerRadius = BDSButtonFullSize / 2.0;
            button.layer.borderWidth = 1.0;
            button.layer.borderColor = UIColor.whiteColor.CGColor;
            button.accessibilityLabel = @"设备隐私配置";
            [button setTitle:@"隐" forState:UIControlStateNormal];
            [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
            button.titleLabel.font = [UIFont boldSystemFontOfSize:17.0];
            [button addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
            UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(buttonPanned:)];
            [button addGestureRecognizer:pan];
            [container addSubview:button];
            objc_setAssociatedObject(overlay, BDSButtonKey, button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [self scheduleButtonCollapse:button];
        }
        [container bringSubviewToFront:button];
    });
}

- (void)buttonTapped:(UIButton *)button {
    self.floatingButtonGeneration++;
    [self openPanel];
    [self scheduleButtonCollapse:button];
}

- (void)scheduleButtonCollapse:(UIButton *)button {
    NSUInteger generation = ++self.floatingButtonGeneration;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(BDSButtonCollapseDelay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (generation != self.floatingButtonGeneration || !button.superview) return;
        [self collapseButton:button];
    });
}

- (void)expandButton:(UIButton *)button animated:(BOOL)animated {
    UIView *container = button.superview;
    if (!container) return;
    self.floatingButtonGeneration++;
    BOOL leftSide = CGRectGetMidX(button.frame) < CGRectGetWidth(container.bounds) / 2.0;
    CGFloat centerY = CGRectGetMidY(button.frame);
    CGRect target = CGRectMake(leftSide ? 4.0 : CGRectGetWidth(container.bounds) - BDSButtonFullSize - 4.0,
                               centerY - BDSButtonFullSize / 2.0,
                               BDSButtonFullSize, BDSButtonFullSize);
    void (^changes)(void) = ^{
        button.frame = target;
        button.backgroundColor = [UIColor colorWithRed:0.92 green:0.12 blue:0.14 alpha:0.90];
        button.layer.cornerRadius = BDSButtonFullSize / 2.0;
        button.layer.borderWidth = 1.0;
        [button setTitle:@"隐" forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont boldSystemFontOfSize:17.0];
    };
    if (animated) [UIView animateWithDuration:0.18 animations:changes]; else changes();
}

- (void)collapseButton:(UIButton *)button {
    UIView *container = button.superview;
    if (!container) return;
    BOOL leftSide = CGRectGetMidX(button.frame) < CGRectGetWidth(container.bounds) / 2.0;
    CGFloat centerY = CGRectGetMidY(button.frame);
    CGFloat hiddenWidth = BDSButtonCollapsedWidth - BDSButtonCollapsedVisibleWidth;
    CGRect target = CGRectMake(leftSide ? -hiddenWidth : CGRectGetWidth(container.bounds) - BDSButtonCollapsedVisibleWidth,
                               centerY - BDSButtonFullSize / 2.0,
                               BDSButtonCollapsedWidth, BDSButtonFullSize);
    [UIView animateWithDuration:0.22 animations:^{
        button.frame = target;
        button.backgroundColor = [UIColor colorWithRed:0.92 green:0.12 blue:0.14 alpha:1.00];
        button.layer.cornerRadius = BDSButtonCollapsedWidth / 2.0;
        button.layer.borderWidth = 0.0;
        [button setTitle:(leftSide ? @"›" : @"‹") forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    }];
}

- (void)buttonPanned:(UIPanGestureRecognizer *)gesture {
    UIButton *button = (UIButton *)gesture.view;
    UIView *container = button.superview;
    if (!button || !container) return;
    if (gesture.state == UIGestureRecognizerStateBegan) {
        [self expandButton:button animated:YES];
        [gesture setTranslation:CGPointZero inView:container];
        return;
    }
    CGPoint translation = [gesture translationInView:container];
    CGPoint center = CGPointMake(button.center.x + translation.x, button.center.y + translation.y);
    CGFloat half = CGRectGetWidth(button.bounds) / 2.0;
    center.x = MIN(MAX(center.x, half + 2.0), CGRectGetWidth(container.bounds) - half - 2.0);
    center.y = MIN(MAX(center.y, half + 44.0), CGRectGetHeight(container.bounds) - half - 20.0);
    button.center = center;
    [gesture setTranslation:CGPointZero inView:container];
    if (gesture.state == UIGestureRecognizerStateEnded ||
        gesture.state == UIGestureRecognizerStateCancelled ||
        gesture.state == UIGestureRecognizerStateFailed) {
        BOOL leftSide = button.center.x < CGRectGetWidth(container.bounds) / 2.0;
        CGFloat targetX = leftSide ? 4.0 : CGRectGetWidth(container.bounds) - BDSButtonFullSize - 4.0;
        CGRect target = CGRectMake(targetX, button.center.y - BDSButtonFullSize / 2.0,
                                   BDSButtonFullSize, BDSButtonFullSize);
        button.autoresizingMask = (leftSide ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin) |
                                  UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        NSInteger yPermille = (NSInteger)(((button.center.y / CGRectGetHeight(container.bounds)) * 1000.0) + 0.5);
        saveConfigValues(@{@"floatingButtonSide": leftSide ? @"left" : @"right",
                           @"floatingButtonYPermille": @(yPermille)});
        [UIView animateWithDuration:0.20 animations:^{ button.frame = target; } completion:^(BOOL finished) {
            (void)finished;
            [self scheduleButtonCollapse:button];
        }];
    }
}

- (void)presentMessage:(NSString *)message title:(NSString *)title {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIViewController *presenter = BDSTopController();
        if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
        [presenter presentViewController:alert animated:YES completion:nil];
    });
}

- (void)showRestartNotice:(BOOL)saved {
    [self presentMessage:(saved ? @"配置已写入。请彻底关闭百度极速版后重新打开。" : @"配置写入失败，请检查 App Documents 目录权限。")
                    title:(saved ? @"保存成功" : @"保存失败")];
}

static void BDSShotTell(NSString *message) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presenter = BDSTopController();
        if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"截屏"
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [presenter presentViewController:alert animated:YES completion:^{
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [alert dismissViewControllerAnimated:YES completion:nil];
            });
        }];
    });
}

static UIImage *BDSShotImage(void) {
    UIWindow *overlay = BDSFloatingOverlayWindow();
    UIWindow *window = BDSMainWindow();
    if (!window || window == overlay) {
        window = nil;
        for (UIWindow *candidate in UIApplication.sharedApplication.windows) {
            if (candidate == overlay || candidate.hidden || candidate.alpha <= 0.01) continue;
            if (candidate.windowLevel > UIWindowLevelNormal) continue;
            window = candidate;
            break;
        }
    }
    if (!window || window.bounds.size.width < 1 || window.bounds.size.height < 1) return nil;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.opaque = YES;
    format.scale = UIScreen.mainScreen.scale;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:window.bounds.size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        (void)context;
        [window drawViewHierarchyInRect:window.bounds afterScreenUpdates:YES];
    }];
}

static void BDSShotSave(UIImage *image) {
    if (!image) {
        BDSShotTell(@"没能截到画面。");
        return;
    }
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        [PHAssetChangeRequest creationRequestForAssetFromImage:image];
    } completionHandler:^(BOOL success, NSError *error) {
        (void)error;
        if (!success) BDSShotTell(@"没能保存到相册。");
    }];
}

static void BDSCaptureScreen(void) {
    UIImage *image = BDSShotImage();
    if (!image) {
        BDSShotTell(@"没能截到画面。");
        return;
    }
    void (^saveNow)(void) = ^{
        BDSShotSave(image);
    };
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
    if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
        saveNow();
        return;
    }
    if (status == PHAuthorizationStatusNotDetermined) {
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus newStatus) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (newStatus == PHAuthorizationStatusAuthorized || newStatus == PHAuthorizationStatusLimited) saveNow();
                else BDSShotTell(@"没有相册权限，没法保存。");
            });
        }];
        return;
    }
    BDSShotTell(@"没有相册权限，没法保存。");
}

- (void)openPanel {
    // 卍解会直接更新当前容器的配置文件；打开面板前重新加载，避免显示旧机型。
    loadConfig();
    UIViewController *presenter=BDSTopController();
    if(!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    BDSActionPage *page=[[BDSActionPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.title=@"卐解 12.08.02";
    page.summaryLead=BDSConfigLead();
    page.summaryRest=BDSConfigRest();
    page.tierSummary=BDSTierSummaryLine(g_config);
    page.udidText=[NSString stringWithFormat:@"UDID：%@", bds_udid_value().length ? bds_udid_value() : @"尚未生成"];
    page.swipeOn=g_bdsSwipeOn;
    __weak BDSActionPage *weakPage=page;
    __weak BDSUIController *weakSelf=self;
    page.configurationProvider=^NSDictionary *{
        return g_config ?: @{};
    };
    page.refreshHeaderData=^{
        loadConfig();
        if (!weakPage) return;
        weakPage.summaryLead=BDSConfigLead();
        weakPage.summaryRest=BDSConfigRest();
        weakPage.tierSummary=BDSTierSummaryLine(g_config);
        weakPage.udidText=[NSString stringWithFormat:@"UDID：%@", bds_udid_value().length ? bds_udid_value() : @"尚未生成"];
        weakPage.swipeOn=g_bdsSwipeOn;
    };
    page.toggleSwipe=^{
        BDSSwipeSetEnabled(!g_bdsSwipeOn);
        if (!weakPage) return;
        weakPage.swipeOn=g_bdsSwipeOn;
        weakPage.summaryLead=BDSConfigLead();
        weakPage.summaryRest=BDSConfigRest();
        weakPage.tierSummary=BDSTierSummaryLine(g_config);
        [weakPage rebuildTableHeader];
        [weakPage.tableView reloadData];
    };
    page.openSwipeParams = ^{
        if (!weakPage.navigationController) return;
        BDSSwipeParamsPage *params = [[BDSSwipeParamsPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
        params.moveOn = g_bdsMoveOn;
        params.backOn = g_bdsBackOn;
        params.tapOn = g_bdsTapOn;
        params.swipeMin = (NSInteger)BDSSwipeLo();
        params.swipeMax = (NSInteger)BDSSwipeHi();
        params.backMin = (NSInteger)BDSSwipeBackLo();
        params.backMax = (NSInteger)BDSSwipeBackHi();
        params.setMove = ^(BOOL on) { BDSSwipeSetMove(on); };
        params.setBack = ^(BOOL on) { BDSSwipeSetBack(on); };
        params.setTap = ^(BOOL on) { BDSSwipeSetTap(on); };
        params.saveSeconds = ^(NSString *key, NSInteger value) {
            saveConfigValues(@{key: @(value)});
        };
        [weakPage.navigationController pushViewController:params animated:YES];
    };
    page.captureScreen = ^{
        UIWindow *overlay = BDSFloatingOverlayWindow();
        void (^shoot)(void) = ^{
            BOOL wasHidden = overlay.hidden;
            overlay.hidden = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.20 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                BDSCaptureScreen();
                overlay.hidden = wasHidden;
            });
        };
        if (weakPage.presentingViewController) {
            [weakPage dismissViewControllerAnimated:YES completion:shoot];
        } else {
            shoot();
        }
    };
    page.runAllRandom = ^{
        [weakPage dismissViewControllerAnimated:YES completion:^{
            [weakSelf randomizeAllProfile];
        }];
    };
    page.openTier = ^(NSDictionary *tier) {
        [weakSelf showTierDetail:tier];
    };
    page.openSelfTest = ^{
        [weakSelf showSelfTest];
    };
    page.restoreSafe = ^{
        [weakPage dismissViewControllerAnimated:YES completion:^{
            [weakSelf showRestartNotice:saveConfigValues(BDSSafeSwitchValues())];
        }];
    };
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:page];
    nav.modalPresentationStyle=UIModalPresentationPageSheet;
    [presenter presentViewController:nav animated:YES completion:nil];
}

- (void)showTierDetail:(NSDictionary *)tier {
    loadConfig();
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    BDSTierDetailPage *page = [[BDSTierDetailPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.tier = tier;
    page.configuration = g_config ?: @{};
    __weak BDSTierDetailPage *weakPage = page;
    __weak BDSUIController *weakSelf = self;
    page.configurationProvider = ^NSDictionary *{
        loadConfig();
        return g_config ?: @{};
    };
    page.saveChanges = ^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        if (changes[@"cuidIsolation"]) merged[@"cuidOff112404"] = @YES;
        if (changes[@"blockStatCashTelemetry"]) merged[@"cashBlockDefault192"] = @YES;
        BOOL ok = saveConfigValues(merged);
        if (ok) loadConfig();
        return ok;
    };

    NSString *tierID = tier[@"id"];
    NSMutableArray<NSDictionary *> *extras = [NSMutableArray array];
    if ([tierID isEqualToString:@"basic"]) {
        [extras addObject:@{
            @"title": @"单独随机整套基础参数",
            @"subtitle": @"只更换机型、系统版本、主机名、Wi-Fi、存储与电池种子",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf randomizeBasicProfile];
                }];
            },
        }];
        [extras addObject:@{
            @"title": @"从机型池手动套用一款机型",
            @"subtitle": @"指定目标机型并自动匹配兼容 iOS 与分辨率",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf showDevicePoolPicker];
                }];
            },
        }];
        [extras addObject:@{
            @"title": @"手动编辑基础硬件参数",
            @"subtitle": @"自定义主机名、内存、地区运营商与磁盘大小",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf showOptionalEditors];
                }];
            },
        }];
    } else if ([tierID isEqualToString:@"medium"]) {
        [extras addObject:@{
            @"title": @"手动编辑 Wi-Fi 名称（SSID）",
            @"subtitle": @"自定义当前伪造的无线网络名称",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf editWiFiSSID];
                }];
            },
        }];
    } else if ([tierID isEqualToString:@"king"]) {
        [extras addObject:@{
            @"title": @"单独随机高级身份（IDFA / IDFV / CUID / UTDID）",
            @"subtitle": @"只更换长期身份参数，不动基础设置",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf randomizeAdvancedProfile];
                }];
            },
        }];
        [extras addObject:@{
            @"title": @"手动编辑 IDFA / IDFV",
            @"subtitle": @"填写标准 UUID 格式的广告标识与设备标识",
            @"action": ^{
                [weakPage dismissViewControllerAnimated:YES completion:^{
                    [weakSelf editIdentifiers];
                }];
            },
        }];
        [extras addObject:@{
            @"title": @"定向指纹细项与单选随机（不锁死）",
            @"subtitle": @"手动勾选系统/机型/屏幕/网页系统/推送 5 项，按需开关或随机",
            @"action": ^{
                [weakSelf showBaiduTargetedSwitches];
            },
        }];
    } else if ([tierID isEqualToString:@"god"]) {
        [extras addObject:@{
            @"title": @"进入设备标识(CUID) 五子项页",
            @"subtitle": @"总开关 + 设备号 / 新号 / 旧号 / 推号 / 搜号 逐项控制",
            @"action": ^{
                [weakSelf showCuidSettings];
            },
        }];
    }
    page.extraActions = extras;

    if (presenter.navigationController) {
        [presenter.navigationController pushViewController:page animated:YES];
        return;
    }
    page.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(closeSettingsPage)];
    [presenter presentViewController:[[UINavigationController alloc] initWithRootViewController:page]
                            animated:YES completion:nil];
}

- (void)showCuidSettings {
    loadConfig();
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    BDSCuidPage *page = [[BDSCuidPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.configuration = g_config ?: @{};
    page.saveChanges = ^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        merged[@"cuidOff112404"] = @YES;
        BOOL ok = saveConfigValues(merged);
        if (ok) loadConfig();
        return ok;
    };
    if (presenter.navigationController) {
        [presenter.navigationController pushViewController:page animated:YES];
        return;
    }
    page.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(closeSettingsPage)];
    [presenter presentViewController:[[UINavigationController alloc] initWithRootViewController:page]
                            animated:YES completion:nil];
}

- (void)showAssociationSettings {
    UIViewController *presenter=BDSTopController();
    BDSAssociationPage *page=[[BDSAssociationPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.configuration=g_config;
    page.saveChanges=^BOOL(NSDictionary *changes) {
        NSMutableDictionary *merged = [changes mutableCopy] ?: [NSMutableDictionary dictionary];
        if (changes[@"cuidIsolation"]) merged[@"cuidOff112404"] = @YES;
        if (changes[@"blockStatCashTelemetry"]) merged[@"cashBlockDefault192"] = @YES;
        return saveConfigValues(merged);
    };
    __weak BDSAssociationPage *weakPage=page;
    page.editParameters=^(NSUInteger group) {
        [weakPage dismissViewControllerAnimated:YES completion:^{
            if(group==0) [self showOptionalEditors];
            else if(group==1) [self showAdvancedEditors];
            else [self editWiFiSSID];
        }];
    };
    if(presenter.navigationController) [presenter.navigationController pushViewController:page animated:YES];
    else {
        page.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(closeSettingsPage)];
        [presenter presentViewController:[[UINavigationController alloc] initWithRootViewController:page] animated:YES completion:nil];
    }
}
- (void)closeSettingsPage { [BDSTopController() dismissViewControllerAnimated:YES completion:nil]; }

- (void)editSystemVersion {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"修改系统版本"
                                                                   message:@"版本和 Build 必须保持匹配；保存后重启生效。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"例如 15.7.1";
        field.text = cfgStr(@"systemVersion", @"15.4.1");
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"例如 19H117";
        field.text = cfgStr(@"systemBuild", @"19E258");
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *version = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *build = [alert.textFields[1].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].uppercaseString;
        NSRange match = [version rangeOfString:@"^[0-9]+\\.[0-9]+(\\.[0-9]+)?$" options:NSRegularExpressionSearch];
        if (match.location == NSNotFound || !build.length || build.length > 16) {
            [self presentMessage:@"请输入有效版本号和 Build，例如 15.7.1 / 19H117。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"systemVersion": version, @"systemBuild": build})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editDeviceName {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"修改设备名称"
                                                                   message:@"UIDevice.model 固定保持为 iPhone。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"deviceName", @"iPhone");
        field.placeholder = @"1 到 32 个字符";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *name = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!name.length || name.length > 32) {
            [self presentMessage:@"设备名称必须为 1 到 32 个字符。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"deviceName": name})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editIdentifiers {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"修改标识符"
                                                                   message:@"只接受标准 UUID；插件不会自动随机生成。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"idfv", @"A1B2C3D4-E5F6-7890-ABCD-EF1234567890");
        field.placeholder = @"IDFV";
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"idfa", @"FEDCBA98-7654-3210-FEDC-BA9876543210");
        field.placeholder = @"IDFA";
        field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *idfv = alert.textFields[0].text.uppercaseString;
        NSString *idfa = alert.textFields[1].text.uppercaseString;
        if (![[NSUUID alloc] initWithUUIDString:idfv] || ![[NSUUID alloc] initWithUUIDString:idfa]) {
            [self presentMessage:@"IDFV 和 IDFA 都必须是有效 UUID。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"idfv": idfv, @"idfa": idfa})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)randomizeAllProfile {
    NSMutableDictionary *values = [BDSRandomBasicProfileValues() mutableCopy];
    if (!values.count) {
        [self presentMessage:@"没有找到可用的机型。" title:@"总一键随机失败"];
        return;
    }
    NSArray<NSArray<NSDictionary *> *> *groups = BDSSettingGroups();
    for (NSString *key in BDSFirstEnabledKeys(groups[0], 6)) values[key] = @YES;
    for (NSString *key in BDSFirstEnabledKeys(groups[1], 3)) values[key] = @YES;
    for (NSDictionary *item in groups[1]) {
        if (![item[@"off"] boolValue] && !values[item[@"key"]]) values[item[@"key"]] = @NO;
    }
    for (NSString *key in BDSFirstEnabledKeys(groups[2], 13)) values[key] = @YES;
    for (NSDictionary *item in groups[2]) {
        if (![item[@"off"] boolValue] && !values[item[@"key"]]) values[item[@"key"]] = @NO;
    }
    values[@"spoofProxyDetection"] = @YES;
    values[@"proxyHideDefaultOn"] = @YES;
    values[@"spoofBaiduTargeted"] = @NO;
    values[@"spoofBaiduTargetedSystem"] = @NO;
    values[@"spoofBaiduTargetedModel"] = @NO;
    values[@"spoofBaiduTargetedPush"] = @NO;
    if (g_lastBasicDevice) {
        [values addEntriesFromDictionary:BDSBaiduScreenSyncValues(g_lastBasicDevice)];
    }
    if (g_lastBasicSystem) {
        [values addEntriesFromDictionary:BDSBaiduSystemSyncValues(g_lastBasicSystem)];
    }
    [values addEntriesFromDictionary:BDSRandomIdentityValues()];
    values[@"localIP"] = BDSRandomPrivateIPv4();
    [values removeObjectForKey:@"cuid"];
    BDSMarkRandomModeRun(values, @"advanced");
    values[@"cuidOff112404"] = @YES;
    if (g_config[@"blockStatCashTelemetry"] != nil) values[@"cashBlockDefault192"] = @YES;
    values[@"configVersion"] = @192;
    if (!saveConfigValuesRemoving(values, @[@"cuid", @"spoofStatCash"])) {
        [self presentMessage:@"配置文件写入失败，参数没有更换。" title:@"保存失败"];
        return;
    }
    NSString *message = [NSString stringWithFormat:
        @"已随机基础参数和高级身份。设备标识保持关闭，CUID 没有换。\n"
         "高级里防越狱检测、Keychain、App Group、WebKit Cookie、自定义 User-Agent 保持关闭。\n"
         "请彻底关闭 App 后重新打开。\n\n"
         "机型：%@\n系统：%@ (%@)\n本地 IP：%@",
        values[@"deviceProfileName"], values[@"systemVersion"], values[@"systemBuild"], values[@"localIP"]];
    [self presentMessage:message title:@"总一键随机已完成"];
}

- (void)randomizeBasicProfile {
    NSMutableDictionary *values = [BDSRandomBasicProfileValues() mutableCopy];
    NSArray<NSArray<NSDictionary *> *> *groups = BDSSettingGroups();
    for (NSString *key in BDSFirstEnabledKeys(groups[0], 6)) values[key] = @YES;
    for (NSString *key in BDSFirstEnabledKeys(groups[1], 3)) values[key] = @YES;
    for (NSDictionary *item in groups[1]) {
        if (![item[@"off"] boolValue] && !values[item[@"key"]]) values[item[@"key"]] = @NO;
    }
    for (NSString *key in BDSFirstEnabledKeys(groups[2], 13)) values[key] = @YES;
    for (NSDictionary *item in groups[2]) {
        if (![item[@"off"] boolValue] && !values[item[@"key"]]) values[item[@"key"]] = @NO;
    }
    values[@"spoofProxyDetection"] = @YES;
    values[@"proxyHideDefaultOn"] = @YES;
    // CUID 设备标识隔离（cuidIsolation）默认关、不随一键基础打开：
    // 改由 X 面板「设备标识(CUID)」单独手动开并勾选子项，这里不写该键、不碰 CUID 锁。
    // 屏幕与系统同步必须放在上面这些开关循环之后：spoofBaiduTargetedScreen /
    // spoofBaiduTargetedUA 落在 groups[1] 的 i>=3 档，写在循环之前会被 @NO 循环覆盖。
    if (g_lastBasicDevice) {
        [values addEntriesFromDictionary:BDSBaiduScreenSyncValues(g_lastBasicDevice)];
    }
    // 定向系统版本键（UA 的 CPU 段读的就是它）也一并同步，否则会一直停在
    // 模板默认值 15.4.1，UA 里就会出现与配置无关的系统号。
    if (g_lastBasicSystem) {
        [values addEntriesFromDictionary:BDSBaiduSystemSyncValues(g_lastBasicSystem)];
    }
    values[@"configVersion"] = @190;
    BOOL saved = saveConfigValues(values);
    if (!saved) {
        [self presentMessage:@"配置文件写入失败，基础参数没有更换。" title:@"保存失败"];
        return;
    }
    // 一键基础不再处理 CUID：不删 CUID 锁、不改变 X 面板写入的 CUID 隔离状态。
    NSString *message = [NSString stringWithFormat:
        @"已随机并保存基础参数。\n"
         "基础 6 项、高级前 3 项、反关联前 12 项已打开。\n"
         "高级身份没有改动。Keychain、App Group、WebKit Cookie、自定义 User-Agent 保持关闭。\n"
         "请彻底关闭 App 后重新打开。\n\n"
         "随机范围：%@\n机型：%@\n系统：%@ (%@)\n"
         "内存：%@ MB\n磁盘：%@ GB\n设备名称：%@",
        BDSDeviceRangeName(), values[@"deviceProfileName"], values[@"systemVersion"], values[@"systemBuild"],
        values[@"memorySize"], values[@"diskSize"], values[@"deviceName"]];
    [self presentMessage:message title:@"基础参数已更换"];
}
#pragma mark - 【七、辅助工具】从机型池手动套用机型

static NSDictionary *BDSProfileApplyValues(NSDictionary *device) {
    if (![device isKindOfClass:NSDictionary.class]) return nil;
    NSDictionary *system = BDSRandomSystemProfileForDevice(device);
    NSArray<NSNumber *> *disks = device[@"disks"];
    NSNumber *disk = [disks isKindOfClass:NSArray.class] && disks.count
        ? disks[arc4random_uniform((uint32_t)disks.count)] : @64;
    NSMutableDictionary *v = [NSMutableDictionary dictionary];
    v[@"enabled"] = @YES;
    v[@"spoofProcessHardware"] = @YES; // 机型/内存/主机名等硬件出口
    v[@"spoofStorage"] = @YES;         // 磁盘容量
    v[@"spoofSysctl"] = @YES;          // hw.machine 等 C 层机型
    v[@"spoofCPU"] = @YES;             // CPU 核数
    v[@"deviceProfileName"] = device[@"name"];
    v[@"deviceModel"] = @"iPhone";
    v[@"marketingModel"] = @"iPhone";
    v[@"systemVersion"] = system[@"version"];
    v[@"systemBuild"] = system[@"build"];
    v[@"kernOSVersion"] = system[@"build"];
    v[@"hwMachine"] = device[@"machine"];
    v[@"hwModel"] = device[@"model"];
    v[@"memorySize"] = device[@"memory"];
    v[@"diskSize"] = disk;
    // 点分辨率（Talos/BBASM）与物理像素（getScreenResolution/bp_resolution）成对写入
    v[@"screenWidth"] = device[@"width"];
    v[@"screenHeight"] = device[@"height"];
    v[@"screenScale"] = device[@"scale"];
    v[@"nativeScreenWidth"] = device[@"nativeWidth"];
    v[@"nativeScreenHeight"] = device[@"nativeHeight"];
    return v;
}

- (void)showDevicePoolPicker {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"从机型池一键套用"
                                                                   message:@"选定机型后自动配套兼容的 iOS 版本/Build、点分辨率与物理像素，并打开百度定向指纹。其他开关不变，保存后请彻底重启百度极速版。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"随机一款并生成整套基础参数"
                                               style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        (void)action;
        __strong typeof(weakSelf) self = weakSelf; if (!self) return;
        [self randomizeBasicProfile];
    }]];
    for (NSDictionary *device in BDSUnifiedDeviceProfiles()) {
        NSString *title = [NSString stringWithFormat:@"%@  %@  %@×%@",
                           device[@"name"], device[@"machine"], device[@"width"], device[@"height"]];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            __strong typeof(weakSelf) self = weakSelf; if (!self) return;
            [self applyChosenDeviceProfile:device];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = presenter.view;
        sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)applyChosenDeviceProfile:(NSDictionary *)device {
    NSDictionary *values = BDSProfileApplyValues(device);
    if (!values.count) {
        [self presentMessage:@"机型参数不完整，未保存。" title:@"套用失败"];
        return;
    }
    BOOL saved = saveConfigValues(values);
    if (!saved) {
        [self presentMessage:@"配置文件写入失败，机型没有更换。" title:@"保存失败"];
        return;
    }
    NSString *msg = [NSString stringWithFormat:
        @"已套用并保存。\n请彻底关闭 App 后重新打开。\n\n"
         "机型：%@（%@）\n系统：iOS %@ (%@)\n点分辨率：%@×%@ @%@x\n物理像素：%@×%@\n"
         "一键定向指纹：参数和开关保持原设置",
        values[@"deviceProfileName"], values[@"hwMachine"],
        values[@"systemVersion"], values[@"systemBuild"],
        values[@"screenWidth"], values[@"screenHeight"], values[@"screenScale"],
        values[@"nativeScreenWidth"], values[@"nativeScreenHeight"]];
    [self presentMessage:msg title:@"机型已套用"];
}

- (void)randomizeTargetedProfile {
    if (!BDSAnyTargetedChildEnabled()) {
        [self presentMessage:@"请先开启至少一个项目，再执行定向随机。" title:@"尚未选择定向项目"];
        return;
    }
    NSMutableArray<NSString *> *selectedNames = [NSMutableArray array];
    NSDictionary<NSString *, NSString *> *names = @{
        @"spoofBaiduTargetedSystem": @"系统版本",
        @"spoofBaiduTargetedModel": @"机型标识",
        @"spoofBaiduTargetedScreen": @"屏幕参数",
        @"spoofBaiduTargetedUA": @"User-Agent",
        @"spoofBaiduTargetedPush": @"Push参数"
    };
    for (NSString *key in BDSTargetedChildKeys()) {
        if (cfgBool(key, NO)) [selectedNames addObject:names[key]];
    }
    NSDictionary *values = BDSRandomTargetedProfileValues();
    if (!values.count) {
        [self presentMessage:@"没有找到可用的机型与兼容 iOS 组合。" title:@"定向随机失败"];
        return;
    }
    if (!saveConfigValues(values)) {
        [self presentMessage:@"配置文件写入失败，定向参数没有更换。" title:@"保存失败"];
        return;
    }
    NSString *message = [NSString stringWithFormat:
        @"本次只随机：%@。\n未选择的定向项目保持关闭，原参数不变。\n\n"
         "基础参数、高级身份参数和常规开关保持不变；全局屏幕 Hook 保持关闭。\n"
         "长期身份值与兼容风险测试 4 项没有更换。请彻底关闭百度极速版后重新打开。",
        [selectedNames componentsJoinedByString:@"、"]];
    [self presentMessage:message title:@"定向指纹参数已更换"];
}

- (void)randomizeAdvancedProfile {
    NSMutableDictionary *values = [BDSRandomIdentityValues() mutableCopy];
    // 与卍解一键高级语义一致：只更换五项身份值，不动开关。
    values[@"configVersion"] = @190;
    BOOL saved = saveConfigValues(values);
    if (!saved) {
        [self presentMessage:@"配置文件写入失败，高级参数没有更换。" title:@"保存失败"];
        return;
    }
    // 作废 CUID 容器锁：下次启动重新清空共享 CUID 钥匙串并重新生成。
    bds_cuidLockInvalidate();
    BOOL idfaHit = bds_diag_load64(&g_diagAdvertising.hits) > 0;
    BOOL idfvHit = bds_diag_load64(&g_diagIDFV.hits) > 0;
    BOOL baiduHit = bds_diag_load64(&g_diagBaiduSDK.hits) > 0;
    NSInteger attStatus = bds_realTrackingAuthorizationStatus();
    NSString *attText = attStatus == 3 ? @"已授权" :
                        attStatus == 2 ? @"已拒绝" :
                        attStatus == 1 ? @"受限制" :
                        attStatus == 0 ? @"未决定" : @"不可用";
    NSString *message = [NSString stringWithFormat:
        @"已随机并保存高级参数；基础参数没有改动。\n"
         "请彻底关闭 App 后重新打开，再通过诊断确认新值被读取。\n\n"
         "ATT：%@\n"
         "IDFA：已保存；运行时%@（未授权时固定返回全零）\n"
         "IDFV：已保存；运行时%@\n"
         "CUID/UTDID/DeviceID：已保存；百度SDK运行时%@\n\n"
         "本进程命中只表示接口被调用过，不代表本次新值已上传。",
        attText, idfaHit ? @"已命中" : @"未命中",
        idfvHit ? @"已命中" : @"未命中",
        baiduHit ? @"已命中" : @"未命中"];
    [self presentMessage:message title:@"高级参数已更换"];
}

- (void)showOptionalSwitches { [self showAssociationSettings]; }

- (void)showOptionalEditors {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"编辑基础参数"
                                                                   message:@"这里只修改本机公开 API 的测试值；对应开关开启并重启后生效。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSDictionary *> *items = @[
        @{@"name": @"主机名与内存", @"selector": NSStringFromSelector(@selector(editProcessHardware))},
        @{@"name": @"语言地区与运营商", @"selector": NSStringFromSelector(@selector(editLocaleCarrier))},
        @{@"name": @"屏幕与磁盘", @"selector": NSStringFromSelector(@selector(editScreenStorage))}
    ];
    for (NSDictionary *item in items) {
        [sheet addAction:[UIAlertAction actionWithTitle:item[@"name"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            SEL selector = NSSelectorFromString(item[@"selector"]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if ([self respondsToSelector:selector]) {
                    ((void (*)(id, SEL))objc_msgSend)(self, selector);
                }
            });
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = presenter.view;
        sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)showAdvancedSwitches { [self showAssociationSettings]; }

- (void)showBaiduTargetedSwitches {
    UIViewController *presenter=BDSTopController();
    BDSTargetedPage *page=[[BDSTargetedPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.selection=[NSMutableSet set];
    for(NSString *key in BDSTargetedChildKeys()) if(cfgBool(key,NO)) [page.selection addObject:key];
    page.selectionChanged=^BOOL(NSSet *selection) {
        NSMutableDictionary *changes=[NSMutableDictionary dictionary];
        for(NSString *key in BDSTargetedChildKeys()) changes[key]=@([selection containsObject:key]);
        changes[@"spoofBaiduTargeted"]=@(selection.count>0);
        return saveConfigValues(changes);
    };
    __weak BDSTargetedPage *weakPage=page;
    page.randomize=^{ [weakPage dismissViewControllerAnimated:YES completion:^{ [self randomizeTargetedProfile]; }]; };
    if(presenter.navigationController) [presenter.navigationController pushViewController:page animated:YES];
    else {
        page.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(closeSettingsPage)];
        [presenter presentViewController:[[UINavigationController alloc] initWithRootViewController:page] animated:YES completion:nil];
    }
}

- (void)showRiskTestSwitches {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"兼容风险测试"
                                                                   message:@"这 4 项可能影响登录、共享数据或网络请求。支持逐项切换，也可一键开启/关闭；修改后请彻底重启百度极速版。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSDictionary *> *items = @[
        @{@"key": @"spoofKeychain", @"name": @"Keychain 拦截"},
        @{@"key": @"spoofAppGroup", @"name": @"App Group 隔离"},
        @{@"key": @"spoofWebKitCookie", @"name": @"WebKit Cookie 过滤"},
        @{@"key": @"spoofUserAgent", @"name": @"User-Agent 自定义（空值透传）"}
    ];
    for (NSDictionary *item in items) {
        NSString *key = item[@"key"];
        NSString *title = [NSString stringWithFormat:@"%@：%@", item[@"name"], BDSOnOff(cfgBool(key, NO))];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            [self showRestartNotice:saveConfigValues(@{key: @(!cfgBool(key, NO))})];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"一键开启本页 4 项"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        (void)action;
        [self showRestartNotice:saveConfigValues(@{
            @"spoofKeychain": @YES,
            @"spoofAppGroup": @YES,
            @"spoofWebKitCookie": @YES,
            @"spoofUserAgent": @YES
        })];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"一键关闭本页 4 项"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        (void)action;
        [self showRestartNotice:saveConfigValues(@{
            @"spoofKeychain": @NO,
            @"spoofAppGroup": @NO,
            @"spoofWebKitCookie": @NO,
            @"spoofUserAgent": @NO
        })];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        (void)action;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [self showAdvancedSwitches]; });
    }]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = presenter.view;
        sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)showAdvancedEditors {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"编辑高级参数"
                                                                   message:@"修改百度 SDK 标识和硬件底层参数；对应开关开启并重启后生效。"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSDictionary *> *items = @[
        @{@"name": @"百度 CUID / UTDID / DeviceID", @"selector": NSStringFromSelector(@selector(editBaiduIdentifiers))},
        @{@"name": @"sysctl 硬件参数", @"selector": NSStringFromSelector(@selector(editSysctlParams))},
        @{@"name": @"自定义 User-Agent", @"selector": NSStringFromSelector(@selector(editUserAgent))}
    ];
    for (NSDictionary *item in items) {
        [sheet addAction:[UIAlertAction actionWithTitle:item[@"name"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            SEL selector = NSSelectorFromString(item[@"selector"]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                if ([self respondsToSelector:selector]) {
                    ((void (*)(id, SEL))objc_msgSend)(self, selector);
                }
            });
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = presenter.view;
        sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
    }
    [presenter presentViewController:sheet animated:YES completion:nil];
}

- (void)editBaiduIdentifiers {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"百度 SDK 标识"
                                                                   message:@"CUID/UTDID 为 32 位十六进制；DeviceID 为 UUID 格式。每台手机必须不同。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSDictionary *> *fields = @[
        @{@"key": @"cuid", @"default": @"A1B2C3D4E5F6A7B8C9D0E1F2A3B4C5D6", @"placeholder": @"CUID（32位十六进制）"},
        @{@"key": @"utdid", @"default": @"a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6", @"placeholder": @"UTDID（32位十六进制）"},
        @{@"key": @"deviceID", @"default": @"A1B2C3D4-E5F6-A7B8-C9D0-E1F2A3B4C5D6", @"placeholder": @"DeviceID（UUID）"}
    ];
    for (NSDictionary *info in fields) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = cfgStr(info[@"key"], info[@"default"]);
            field.placeholder = info[@"placeholder"];
            field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        }];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *cuid = alert.textFields[0].text.uppercaseString;
        NSString *utdid = alert.textFields[1].text.lowercaseString;
        NSString *deviceID = alert.textFields[2].text.uppercaseString;
        NSCharacterSet *hexUpper = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF"];
        NSCharacterSet *hexLower = [NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"];
        BOOL cuidValid = cuid.length == 32 && [cuid rangeOfCharacterFromSet:hexUpper.invertedSet].location == NSNotFound;
        BOOL utdidValid = utdid.length == 32 && [utdid rangeOfCharacterFromSet:hexLower.invertedSet].location == NSNotFound;
        BOOL deviceIDValid = [[NSUUID alloc] initWithUUIDString:deviceID] != nil;
        if (!cuidValid || !utdidValid || !deviceIDValid) {
            [self presentMessage:@"CUID/UTDID 必须是 32 位十六进制，DeviceID 必须是有效 UUID。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"cuid": cuid, @"utdid": utdid, @"deviceID": deviceID})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editSysctlParams {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"sysctl 硬件参数"
                                                                   message:@"这些值必须与设备型号匹配，否则容易被识别。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSDictionary *> *fields = @[
        @{@"key": @"hwMachine", @"default": @"iPhone14,6", @"placeholder": @"hw.machine，例如 iPhone14,6"},
        @{@"key": @"hwModel", @"default": @"D49AP", @"placeholder": @"hw.model，例如 D49AP"},
        @{@"key": @"kernOSVersion", @"default": @"19E258", @"placeholder": @"kern.osversion，例如 19E258"}
    ];
    for (NSDictionary *info in fields) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = cfgStr(info[@"key"], info[@"default"]);
            field.placeholder = info[@"placeholder"];
            field.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        }];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *machine = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *model = [alert.textFields[1].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *osver = [alert.textFields[2].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].uppercaseString;
        if (!machine.length || machine.length > 32 || !model.length || model.length > 32 || !osver.length || osver.length > 16) {
            [self presentMessage:@"请检查各参数长度（machine/model 不超过 32，osversion 不超过 16）。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"hwMachine": machine, @"hwModel": model, @"kernOSVersion": osver})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editUserAgent {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"自定义 User-Agent"
                                                                   message:@"留空时完整透传百度原始 User-Agent；只有明确填写时才替换。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"userAgent", @"");
        field.placeholder = @"留空透传原始值";
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *ua = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        [self showRestartNotice:saveConfigValues(@{@"userAgent": ua ?: @""})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)showAntiAssociation { [self showAssociationSettings]; }

- (void)editWiFiSSID {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"伪造 WiFi SSID"
                                                                   message:@"留空时返回 NULL（相当于获取不到 WiFi 信息）；填写后返回这个名字，路由器地址用已经保存的那一个。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"wifiSSID", @"");
        field.placeholder = @"留空 = 隐藏 WiFi 信息";
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *ssid = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSUInteger byteLength = [ssid lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (byteLength > 32) {
            [self presentMessage:@"WiFi SSID 最多 32 个 UTF-8 字节；中文和 emoji 通常会占多个字节。"
                            title:@"SSID 过长"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"wifiSSID": ssid ?: @""})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editProcessHardware {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"主机名与内存"
                                                                   message:@"内存单位为 MB，建议只用于兼容性测试。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = cfgStr(@"kernHostname", @"iPhone");
        field.placeholder = @"主机名（1 到 64 个字符）";
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [NSString stringWithFormat:@"%ld", (long)cfgInt(@"memorySize", 4096)];
        field.placeholder = @"内存 MB（512 到 16384）";
        field.keyboardType = UIKeyboardTypeNumberPad;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSString *host = [alert.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSInteger memory = alert.textFields[1].text.integerValue;
        if (!host.length || host.length > 64 || memory < 512 || memory > 16384) {
            [self presentMessage:@"主机名须为 1 到 64 个字符，内存须为 512 到 16384 MB。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{@"kernHostname": host, @"memorySize": @(memory)})];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editLocaleCarrier {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"语言地区与运营商"
                                                                   message:@"依次填写 Locale、运营商、MCC、MNC、国家码。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSDictionary *> *fields = @[
        @{@"key": @"localeIdentifier", @"default": @"zh_CN", @"placeholder": @"Locale，例如 zh_CN"},
        @{@"key": @"carrierName", @"default": @"中国移动", @"placeholder": @"运营商名称"},
        @{@"key": @"mcc", @"default": @"460", @"placeholder": @"MCC，例如 460"},
        @{@"key": @"mnc", @"default": @"00", @"placeholder": @"MNC，例如 00"},
        @{@"key": @"isoCountryCode", @"default": @"cn", @"placeholder": @"国家码，例如 cn"}
    ];
    for (NSDictionary *info in fields) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = cfgStr(info[@"key"], info[@"default"]);
            field.placeholder = info[@"placeholder"];
            field.autocapitalizationType = UITextAutocapitalizationTypeNone;
            if ([info[@"key"] isEqualToString:@"mcc"] || [info[@"key"] isEqualToString:@"mnc"]) {
                field.keyboardType = UIKeyboardTypeNumberPad;
            }
        }];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSMutableArray<NSString *> *values = [NSMutableArray array];
        for (UITextField *field in alert.textFields) {
            [values addObject:[field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @""];
        }
        NSString *locale = values[0];
        NSString *carrier = values[1];
        NSString *mcc = values[2];
        NSString *mnc = values[3];
        NSString *country = values[4].lowercaseString;
        NSCharacterSet *nonDigits = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
        BOOL valid = locale.length >= 2 && locale.length <= 16 && carrier.length >= 1 && carrier.length <= 32 &&
                     mcc.length == 3 && [mcc rangeOfCharacterFromSet:nonDigits].location == NSNotFound &&
                     mnc.length >= 2 && mnc.length <= 3 && [mnc rangeOfCharacterFromSet:nonDigits].location == NSNotFound &&
                     country.length == 2 && [country rangeOfCharacterFromSet:NSCharacterSet.letterCharacterSet.invertedSet].location == NSNotFound;
        if (!valid) {
            [self presentMessage:@"请检查 Locale、运营商名称、3 位 MCC、2 到 3 位 MNC 和 2 位国家码。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{
            @"localeIdentifier": locale, @"carrierName": carrier,
            @"mcc": mcc, @"mnc": mnc, @"isoCountryCode": country
        })];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)editScreenStorage {
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"屏幕与磁盘"
                                                                   message:@"屏幕参数会影响布局，建议先记录原值。磁盘单位为 GB。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    NSArray<NSDictionary *> *fields = @[
        @{@"key": @"screenWidth", @"default": @375, @"placeholder": @"逻辑宽度"},
        @{@"key": @"screenHeight", @"default": @667, @"placeholder": @"逻辑高度"},
        @{@"key": @"screenScale", @"default": @2, @"placeholder": @"缩放倍数"},
        @{@"key": @"diskSize", @"default": @64, @"placeholder": @"磁盘 GB"}
    ];
    for (NSDictionary *info in fields) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = [NSString stringWithFormat:@"%ld", (long)cfgInt(info[@"key"], [info[@"default"] integerValue])];
            field.placeholder = info[@"placeholder"];
            field.keyboardType = UIKeyboardTypeNumberPad;
        }];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        NSInteger width = alert.textFields[0].text.integerValue;
        NSInteger height = alert.textFields[1].text.integerValue;
        NSInteger scale = alert.textFields[2].text.integerValue;
        NSInteger disk = alert.textFields[3].text.integerValue;
        if (width < 200 || width > 1500 || height < 200 || height > 3000 ||
            scale < 1 || scale > 4 || disk < 8 || disk > 2048) {
            [self presentMessage:@"宽度须为 200–1500，高度 200–3000，缩放 1–4，磁盘 8–2048 GB。" title:@"格式错误"];
            return;
        }
        [self showRestartNotice:saveConfigValues(@{
            @"screenWidth": @(width), @"screenHeight": @(height),
            @"nativeScreenWidth": @(width * scale),
            @"nativeScreenHeight": @(height * scale),
            @"screenScale": @(scale), @"diskSize": @(disk)
        })];
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)copyDiagnosticText:(NSString *)text {
    UIPasteboard.generalPasteboard.string = text ?: @"";
    [self presentMessage:@"结果已经写入系统剪贴板。" title:@"复制成功"];
}

- (void)shareDiagnosticText:(NSString *)text {
    NSString *fileName = [NSString stringWithFormat:@"BDSpoofer_diagnostics_%lld.txt",
        (long long)NSDate.date.timeIntervalSince1970];
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:fileName];
    NSError *error = nil;
    BOOL saved = [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&error];
    if (!saved) {
        [self presentMessage:(error.localizedDescription ?: @"TXT 文件生成失败。") title:@"导出失败"];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.30 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIViewController *presenter = BDSTopController();
        if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[[NSURL fileURLWithPath:path]] applicationActivities:nil];
        if (share.popoverPresentationController) {
            share.popoverPresentationController.sourceView = presenter.view;
            share.popoverPresentationController.sourceRect = CGRectMake(
                CGRectGetMidX(presenter.view.bounds), CGRectGetMidY(presenter.view.bounds), 1, 1);
        }
        [presenter presentViewController:share animated:YES completion:nil];
    });
}

static NSDictionary *BDSBuildSixTierSelfTestReport(void);

- (void)showSelfTest {
    loadConfig();
    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    BDSSelfTestPage *page = [[BDSSelfTestPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    __weak BDSUIController *weakSelf = self;
    page.reportProvider = ^NSDictionary *{
        return BDSBuildSixTierSelfTestReport();
    };
    page.copyReport = ^(NSString *text) {
        UIPasteboard.generalPasteboard.string = text ?: @"";
    };
    page.shareReport = ^(NSString *text) {
        [weakSelf shareDiagnosticText:text ?: @""];
    };
    page.resetCounters = ^{
        bds_diag_reset_all();
    };
    page.openLegacyCuidProbe = ^{
        [weakSelf showDeviceIDProbe];
    };
    if (presenter.navigationController) {
        [presenter.navigationController pushViewController:page animated:YES];
        return;
    }
    page.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(closeSettingsPage)];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [presenter presentViewController:nav animated:YES completion:nil];
}

- (void)showHookDiagnostics {
    NSMutableString *message = [NSMutableString stringWithString:
        @"范围：百度极速版当前进程；不代表这些值已经上传到服务器。\n"
         "读取表示 App 调用了对应 API；返回状态表示插件交给 App 的结果类型。\n"
         "统计从 App 启动或上次清零开始。"];
    [message appendFormat:@"\n定向开关：总 %@｜系统 %@｜机型 %@｜屏幕 %@｜UA %@｜Push %@｜IDFV跟随高级身份 %@",
        BDSOnOff(cfgBool(@"spoofBaiduTargeted", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduTargetedSystem", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduTargetedModel", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduTargetedScreen", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduTargetedUA", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduTargetedPush", NO)),
        BDSOnOff(cfgBool(@"spoofBaiduSDK", NO))];
    BDSAppendDiagLine(message, @"UIDevice", &g_diagUIDevice);
    BDSAppendDiagLine(message, @"IDFV", &g_diagIDFV);
    BDSAppendDiagLine(message, @"IDFA", &g_diagAdvertising);
    BDSAppendDiagLine(message, @"NSProcessInfo", &g_diagProcess);
    BDSAppendDiagLine(message, @"语言 / 运营商", &g_diagLocaleCarrier);
    BDSAppendDiagLine(message, @"屏幕 / 磁盘", &g_diagScreenStorage);
    BDSAppendDiagLine(message, @"百度 SDK 标识", &g_diagBaiduSDK);
    BDSAppendDiagLine(message, @"百度定向指纹", &g_diagBaiduTargeted);
    // 屏幕/UA 改写的实际取值，直接显示在这里，不再依赖外部探针。
    // 外部探针自己也要挂钩子，会和插件抢同一个方法的实现顺序，
    // 导致“探针看到的”未必等于“百度和插件实际交换的值”，反而误导判断。
    {
        NSDictionary *uaDbg = BDSpooferUADebugSnapshot();
        if (uaDbg.count) {
            [message appendString:@"\n\n--- 屏幕 / UA 改写实际值（插件内部记录）---"];
            for (NSString *tag in @[@"汇总. 开关", @"汇总. 取到的值",
                                    @"屏幕. screenInfo 写入", @"屏幕. windowInfo 写入",
                                    @"出口. platformInfo", @"出口. platformInfo 改后",
                                    @"出口. getBasicPlatformInfo", @"出口. getBasicPlatformInfo 改后",
                                    @"A. 走到 tg_rewrite_ua（整段，含 P2）",
                                    @"A. 输入 userAgent", @"A. 输出 userAgent",
                                    @"C. 两个 UA 分支都没进"]) {
                NSString *v = uaDbg[tag];
                if (!v.length) continue;
                [message appendFormat:@"\n%@：%@", tag, v];
            }
        } else {
            [message appendString:@"\n\n--- 屏幕 / UA 改写实际值 ---\n(本次启动还没走到改写路径)"];
        }
    }
    BDSAppendDiagLine(message, @"sysctlbyname", &g_diagSysctl);
    BDSAppendDiagLine(message, @"Keychain", &g_diagKeychain);
    BDSAppendDiagLine(message, @"User-Agent", &g_diagUserAgent);
    BDSAppendDiagLine(message, @"dyld 镜像名", &g_diagDyld);
    BDSAppendDiagLine(message, @"C 文件查询", &g_diagCFiles);
    BDSAppendDiagLine(message, @"ObjC 文件 / URL", &g_diagObjCJailbreak);
    BDSAppendDiagLine(message, @"NSBundle 遍历", &g_diagBundles);
    [message appendString:@"\n\n--- 反关联增强统计 ---"];
    BDSAppendDiagLine(message, @"WiFi SSID/BSSID", &g_diagWiFi);
    BDSAppendDiagLine(message, @"本地 IP", &g_diagLocalIP);
    BDSAppendDiagLine(message, @"App Group", &g_diagAppGroup);
    BDSAppendDiagLine(message, @"剪贴板", &g_diagPasteboard);
    BDSAppendDiagLine(message, @"启动时间", &g_diagBootTime);
    BDSAppendDiagLine(message, @"CPU 参数", &g_diagCPU);
    BDSAppendDiagLine(message, @"定位", &g_diagLocation);
    BDSAppendDiagLine(message, @"代理设置", &g_diagProxy);
    BDSAppendDiagLine(message, @"磁盘剩余空间", &g_diagStatfs);
    BDSAppendDiagLine(message, @"dlopen 反检测", &g_diagDlopen);
    BDSAppendDiagLine(message, @"iCloud 容器", &g_diagUbiquity);
    BDSAppendDiagLine(message, @"隐私权限", &g_diagPrivacy);
    BDSAppendDiagLine(message, @"WebKit Cookie", &g_diagWebKitCookie);
    BDSAppendDiagLine(message, @"电池电量", &g_diagBattery);
    BDSAppendDiagLine(message, @"已装 App", &g_diagInstallList);
    BDSAppendDiagLine(message, @"探测已装 App", &g_diagProbe);
    BDSAppendDiagLine(message, @"启动时间上报拦截", &g_diagBlockLaunchTime);
    [message appendString:BDSSwipeDiagnostics()];

    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Hook 命中统计"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"复制结果" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [self copyDiagnosticText:message];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"分享 TXT" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [self shareDiagnosticText:message];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        (void)action;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [self showSelfTest]; });
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

static NSString *bds_sysctl_text(int (*fn)(const char *, void *, size_t *, void *, size_t), const char *name) {
    if (!fn) return @"(未接上)";
    char buf[256];
    memset(buf, 0, sizeof(buf));
    size_t len = sizeof(buf);
    if (fn(name, buf, &len, NULL, 0) != 0 || !buf[0]) return @"(读不到)";
    return [NSString stringWithUTF8String:buf] ?: @"(读不到)";
}

static NSString *bds_sysctl_mem_mb(int (*fn)(const char *, void *, size_t *, void *, size_t)) {
    if (!fn) return @"(未接上)";
    uint64_t bytes = 0;
    size_t len = sizeof(bytes);
    if (fn("hw.memsize", &bytes, &len, NULL, 0) != 0) return @"(读不到)";
    return [NSString stringWithFormat:@"%llu MB", (unsigned long long)(bytes / (1024ULL * 1024ULL))];
}

static NSString *bds_sysctl_family(int (*fn)(const char *, void *, size_t *, void *, size_t)) {
    if (!fn) return @"(未接上)";
    uint32_t family = 0;
    size_t len = sizeof(family);
    if (fn("hw.cpufamily", &family, &len, NULL, 0) != 0) return @"(读不到)";
    return [NSString stringWithFormat:@"0x%08x", family];
}

static NSString *bds_mg_text(CFTypeRef (*fn)(CFStringRef), CFStringRef key) {
    if (!fn) return @"(未接上)";
    CFTypeRef value = fn(key);
    if (!value) return @"(读不到)";
    NSString *text = @"(非文本)";
    if (CFGetTypeID(value) == CFStringGetTypeID()) text = [(__bridge NSString *)value copy];
    CFRelease(value);
    return text;
}

static void bds_align_row(NSMutableString *text, NSString *title, NSString *original, NSString *expected, NSString *current) {
    NSString *effect = @"否";
    if ([current isEqualToString:@"(未接上)"] || [current isEqualToString:@"(读不到)"] ||
        [original isEqualToString:@"(未接上)"]) effect = @"未接上";
    else if ([expected isEqualToString:@"保持真机"]) effect = [current isEqualToString:original] ? @"是（保持真机）" : @"否";
    else if (expected.length && [current isEqualToString:expected]) effect = @"是";
    [text appendFormat:@"\n%@\n原始 %@\n配置 %@\n当前 %@\n生效 %@", title, original, expected, current, effect];
}

static NSString *BDSAlignmentSelfCheck(void) {
    NSMutableString *text = [NSMutableString stringWithString:@"\n\n--- 机型对齐（原始是这台手机，当前是插件交给 App 的值）---"];
    NSString *memExpected = [NSString stringWithFormat:@"%ld MB", (long)cfgInt(@"memorySize", 4096)];
    bds_align_row(text, @"内存 hw.memsize",
                  bds_sysctl_mem_mb(orig_sysctlbyname), memExpected, bds_sysctl_mem_mb(sysctlbyname));
    NSString *familyExpected = g_fakeCPUFamily
        ? [NSString stringWithFormat:@"0x%08x", g_fakeCPUFamily] : @"保持真机";
    bds_align_row(text, @"芯片 hw.cpufamily",
                  bds_sysctl_family(orig_sysctlbyname), familyExpected, bds_sysctl_family(sysctlbyname));
    bds_align_row(text, @"机型 ProductType",
                  bds_mg_text(orig_MGCopyAnswer, CFSTR("ProductType")),
                  [NSString stringWithUTF8String:g_hwMachine] ?: @"",
                  bds_mg_text(bds_my_MGCopyAnswer, CFSTR("ProductType")));
    bds_align_row(text, @"主板 HWModelStr",
                  bds_mg_text(orig_MGCopyAnswer, CFSTR("HWModelStr")),
                  [NSString stringWithUTF8String:g_hwModel] ?: @"",
                  bds_mg_text(bds_my_MGCopyAnswer, CFSTR("HWModelStr")));
    NSString *releaseExpected = g_kernOSRelease[0] ? [NSString stringWithUTF8String:g_kernOSRelease] : @"保持真机";
    bds_align_row(text, @"内核 kern.osrelease",
                  bds_sysctl_text(orig_sysctlbyname, "kern.osrelease"),
                  releaseExpected,
                  bds_sysctl_text(sysctlbyname, "kern.osrelease"));
    NSString *realUname = @"(未接上)";
    NSString *currentUname = @"(未接上)";
    if (orig_uname) {
        struct utsname realName;
        memset(&realName, 0, sizeof(realName));
        if (orig_uname(&realName) == 0) realUname = [NSString stringWithUTF8String:realName.version] ?: @"(读不到)";
    }
    struct utsname nowName;
    memset(&nowName, 0, sizeof(nowName));
    if (uname(&nowName) == 0) currentUname = [NSString stringWithUTF8String:nowName.version] ?: @"(读不到)";
    NSString *versionExpected = g_unameVersion[0] ? [NSString stringWithUTF8String:g_unameVersion] : @"保持真机";
    bds_align_row(text, @"内核 uname.version", realUname, versionExpected, currentUname);
    return text;
}

static NSString *bds_diag_short_hits(BDSDiagCounter *c) {
    uint64_t hits = bds_diag_load64(&c->hits);
    if (hits == 0) return @"0 次";
    uint64_t changed = bds_diag_load64(&c->changed);
    uint64_t blocked = bds_diag_load64(&c->blocked);
    if (blocked > 0) return [NSString stringWithFormat:@"拦 %llu/%llu", (unsigned long long)blocked, (unsigned long long)hits];
    if (changed > 0) return [NSString stringWithFormat:@"改 %llu/%llu", (unsigned long long)changed, (unsigned long long)hits];
    return [NSString stringWithFormat:@"读 %llu 次", (unsigned long long)hits];
}

static NSDictionary *bds_st_row(NSString *name, NSString *detail, NSString *right, NSString *state, BOOL hasHit) {
    return @{
        @"name": name ?: @"",
        @"detail": detail ?: @"",
        @"right": right ?: @"",
        @"state": state ?: @"off",
        @"hasHit": @(hasHit),
    };
}

// 统一六级可视化诊断自检报告：
// 严格按「一、基础 → 二、中级 → 三、高级 → 四、王级 → 五、神级 → 六、禁区 → 七、辅助工具」
// 合并 API 原值/当前值、硬件对齐、定向改写快照、CUID 状态与 Hook 命中统计，
// 同时生成结构化 plainText 供「复制」与「分享 TXT」导出。
static NSDictionary *BDSBuildSixTierSelfTestReport(void) {
    UIDevice *device = UIDevice.currentDevice;
    NSProcessInfo *process = NSProcessInfo.processInfo;
    typedef NSString *(*StringGetterIMP)(id, SEL);
    typedef NSUUID *(*UUIDGetterIMP)(id, SEL);
    typedef unsigned long long (*MemoryGetterIMP)(id, SEL);

    BOOL basicOn = cfgBool(@"enabled", NO);
    NSString *curVer = device.systemVersion ?: @"nil";
    NSString *realVer = orig_systemVersion ? ((StringGetterIMP)orig_systemVersion)(device, @selector(systemVersion)) : curVer;
    NSString *curName = device.name ?: @"nil";
    NSString *realName = orig_name ? ((StringGetterIMP)orig_name)(device, @selector(name)) : curName;
    NSString *curProc = process.operatingSystemVersionString ?: @"nil";
    unsigned long long curMem = process.physicalMemory / (1024ULL * 1024ULL);
    unsigned long long realMem = orig_physicalMemory
        ? ((MemoryGetterIMP)orig_physicalMemory)(process, @selector(physicalMemory)) / (1024ULL * 1024ULL) : curMem;

    NSString *realTZ = @"(未知)";
    if (orig_localTimeZone) {
        NSTimeZone *tz = ((NSTimeZone *(*)(id, SEL))orig_localTimeZone)(NSTimeZone.class, @selector(localTimeZone));
        if (tz) realTZ = [NSString stringWithFormat:@"%@ (UTC%+ld)", tz.name, (long)(tz.secondsFromGMT / 3600)];
    }
    NSTimeZone *curTZObj = NSTimeZone.localTimeZone;
    NSString *curTZ = curTZObj ? [NSString stringWithFormat:@"%@ (UTC%+ld)", curTZObj.name, (long)(curTZObj.secondsFromGMT / 3600)] : @"(未知)";

    // ---- 一、基础 ----
    NSMutableArray<NSDictionary *> *basicRows = [NSMutableArray array];
    {
        uint64_t h = bds_diag_load64(&g_diagUIDevice.hits);
        NSString *cfgVer = cfgStr(@"systemVersion", @"15.4.1");
        BOOL match = !basicOn || [curVer isEqualToString:cfgVer];
        [basicRows addObject:bds_st_row(
            @"系统版本 & 设备名",
            [NSString stringWithFormat:@"iOS：%@ → %@（配置 %@ / %@）\n设备名：%@ → %@",
                realVer, curVer, cfgVer, cfgStr(@"systemBuild", @""), realName, curName],
            basicOn ? bds_diag_short_hits(&g_diagUIDevice) : @"已关",
            !basicOn ? @"off" : (match ? @"ok" : @"warn"),
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofProcessHardware", NO);
        uint64_t h = bds_diag_load64(&g_diagProcess.hits);
        [basicRows addObject:bds_st_row(
            @"主机名与内存（NSProcessInfo）",
            [NSString stringWithFormat:@"内存：%llu MB → %llu MB（配置 %ld MB）\n系统串：%@",
                realMem, curMem, (long)cfgInt(@"memorySize", 4096), curProc],
            on ? bds_diag_short_hits(&g_diagProcess) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofLocale", NO);
        uint64_t h = bds_diag_load64(&g_diagLocaleCarrier.hits);
        [basicRows addObject:bds_st_row(
            @"语言地区、时区与蜂窝",
            [NSString stringWithFormat:@"时区：%@ → %@\n蜂窝：%@ → %@",
                realTZ, curTZ, bds_radio_seen(YES), bds_radio_seen(NO)],
            (on || cfgBool(@"spoofCarrier", NO)) ? bds_diag_short_hits(&g_diagLocaleCarrier) : @"已关",
            (on || cfgBool(@"spoofCarrier", NO)) ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofStorage", NO);
        uint64_t h = bds_diag_load64(&g_diagScreenStorage.hits);
        [basicRows addObject:bds_st_row(
            @"存储容量（NSFileManager）",
            [NSString stringWithFormat:@"配置总容量：%ld GB · 剩余比例 %ld%%",
                (long)cfgInt(@"diskSize", 64), (long)cfgInt(@"diskFreePercent", 50)],
            on ? bds_diag_short_hits(&g_diagScreenStorage) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }

    // ---- 二、中级 ----
    NSMutableArray<NSDictionary *> *mediumRows = [NSMutableArray array];
    {
        BOOL on = cfgBool(@"spoofWiFi", NO);
        uint64_t h = bds_diag_load64(&g_diagWiFi.hits);
        NSString *realSSID = @"(无)", *curSSID = @"(无)", *curBSSID = @"(无)";
        if (orig_CNCopyCurrentNetworkInfo) {
            CFDictionaryRef ri = orig_CNCopyCurrentNetworkInfo(kCNNetworkInfoKeySSID);
            if (ri) {
                NSString *s = (__bridge NSString *)CFDictionaryGetValue(ri, kCNNetworkInfoKeySSID);
                if ([s isKindOfClass:NSString.class] && s.length) realSSID = s;
                CFRelease(ri);
            }
        }
        CFDictionaryRef ci = CNCopyCurrentNetworkInfo(kCNNetworkInfoKeySSID);
        if (ci) {
            NSString *s = (__bridge NSString *)CFDictionaryGetValue(ci, kCNNetworkInfoKeySSID);
            if ([s isKindOfClass:NSString.class] && s.length) curSSID = s;
            NSString *b = (__bridge NSString *)CFDictionaryGetValue(ci, kCNNetworkInfoKeyBSSID);
            if ([b isKindOfClass:NSString.class] && b.length) curBSSID = b;
            CFRelease(ci);
        }
        [mediumRows addObject:bds_st_row(
            @"Wi-Fi 名称与路由器 MAC",
            [NSString stringWithFormat:@"SSID：%@ → %@（配置 %@）\nBSSID：%@",
                realSSID, curSSID, cfgStr(@"wifiSSID", @"(空)"), curBSSID],
            on ? bds_diag_short_hits(&g_diagWiFi) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofLocalIP", NO);
        uint64_t h = bds_diag_load64(&g_diagLocalIP.hits);
        NSString *realIP = bds_real_lan_ip();
        NSString *curIP = bds_current_lan_ip();
        [mediumRows addObject:bds_st_row(
            @"本地内网 IP",
            [NSString stringWithFormat:@"%@ → %@（配置 %@）",
                realIP, curIP, cfgStr(@"localIP", @"(未抽到)")],
            on ? bds_diag_short_hits(&g_diagLocalIP) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofProxyDetection", YES);
        uint64_t h = bds_diag_load64(&g_diagProxy.hits);
        [mediumRows addObject:bds_st_row(
            @"代理 / VPN 检测隐藏",
            on ? @"已开启（默认常开，隐藏 utun 与系统代理）" : @"已关闭（暴露系统代理状态）",
            on ? bds_diag_short_hits(&g_diagProxy) : @"已关",
            on ? @"ok" : @"warn",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofBootTime", NO);
        uint64_t h = bds_diag_load64(&g_diagBootTime.hits);
        NSTimeInterval wallUp = bds_wall_uptime_now();
        NSTimeInterval realSysUp = bds_real_awake_uptime();
        NSString *detail = [NSString stringWithFormat:@"真机：墙钟 %@ / 清醒 %@",
                            bds_format_duration(wallUp), bds_format_duration(realSysUp)];
        NSString *state = on ? @"ok" : @"off";
        if (on) {
            NSTimeInterval fakeUp = 0, fromBoot = 0;
            double delta = bds_boot_consistency_delta(&fakeUp, &fromBoot);
            BOOL consistent = (delta >= 0 && delta < 120);
            if (!consistent) state = @"warn";
            detail = [NSString stringWithFormat:@"%@\nApp 读到：%@（双路一致：%@）",
                      detail, bds_format_duration(fakeUp),
                      delta < 0 ? @"无法比较" : (consistent ? [NSString stringWithFormat:@"是，差 %.0f 秒", delta]
                                                            : [NSString stringWithFormat:@"否，差 %.0f 秒", delta])];
        }
        [mediumRows addObject:bds_st_row(
            @"启动时间 / 运行时长",
            detail,
            on ? bds_diag_short_hits(&g_diagBootTime) : @"已关",
            state,
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofBattery", NO);
        uint64_t h = bds_diag_load64(&g_diagBattery.hits);
        NSString *detail = @"已关闭（使用真机电量）";
        if (on) {
            NSInteger shown = (NSInteger)lroundf(bds_battery_level() * 100.0f);
            NSInteger base = cfgInt(@"batteryBasePct", 0);
            NSInteger floorPct = cfgInt(@"batteryFloorPct", 25);
            detail = [NSString stringWithFormat:@"当前 %ld%% · 今日起始 %ld%% · 下限 %ld%% · 未充电",
                      (long)shown, (long)base, (long)floorPct];
        }
        [mediumRows addObject:bds_st_row(
            @"电池电量与未充电状态",
            detail,
            on ? bds_diag_short_hits(&g_diagBattery) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        bds_install_hook_ad();
        bds_probe_hook();
        uint64_t asks = bds_diag_load64(&g_diagInstallList.hits);
        uint64_t probeAsks = bds_diag_load64(&g_diagProbe.hits);
        [mediumRows addObject:bds_st_row(
            @"已装 App 名单与探测回答",
            [NSString stringWithFormat:@"名单：%@\n广告来问 %llu 次 · 探测 %llu 次 · 系统问过：%@",
                bds_install_summary(), (unsigned long long)asks, (unsigned long long)probeAsks,
                bds_scheme_ask_summary()],
            [NSString stringWithFormat:@"问 %llu 次", (unsigned long long)(asks + probeAsks)],
            @"ok",
            (asks + probeAsks) > 0)];
    }

    // ---- 三、高级 ----
    NSMutableArray<NSDictionary *> *advRows = [NSMutableArray array];
    {
        BOOL sysOn = cfgBool(@"spoofSysctl", NO);
        uint64_t h = bds_diag_load64(&g_diagSysctl.hits);
        NSString *memOrig = bds_sysctl_mem_mb(orig_sysctlbyname);
        NSString *memCur = bds_sysctl_mem_mb(sysctlbyname);
        NSString *memExp = [NSString stringWithFormat:@"%ld MB", (long)cfgInt(@"memorySize", 4096)];
        NSString *famCur = bds_sysctl_family(sysctlbyname);
        NSString *famExp = g_fakeCPUFamily ? [NSString stringWithFormat:@"0x%08x", g_fakeCPUFamily] : @"保持真机";
        NSString *ptCur = bds_mg_text(bds_my_MGCopyAnswer, CFSTR("ProductType"));
        NSString *ptExp = [NSString stringWithUTF8String:g_hwMachine] ?: @"";
        NSString *hmCur = bds_mg_text(bds_my_MGCopyAnswer, CFSTR("HWModelStr"));
        NSString *hmExp = [NSString stringWithUTF8String:g_hwModel] ?: @"";
        NSString *relCur = bds_sysctl_text(sysctlbyname, "kern.osrelease");
        NSString *relExp = g_kernOSRelease[0] ? [NSString stringWithUTF8String:g_kernOSRelease] : @"保持真机";
        NSString *unameCur = @"(未接上)";
        struct utsname nowName; memset(&nowName, 0, sizeof(nowName));
        if (uname(&nowName) == 0) unameCur = [NSString stringWithUTF8String:nowName.version] ?: @"(读不到)";
        NSString *unameExp = g_unameVersion[0] ? [NSString stringWithUTF8String:g_unameVersion] : @"保持真机";

        int okCnt = 0;
        if ([memCur isEqualToString:memExp]) okCnt++;
        if ([famExp isEqualToString:@"保持真机"] || [famCur isEqualToString:famExp]) okCnt++;
        if (ptExp.length && [ptCur isEqualToString:ptExp]) okCnt++;
        if (hmExp.length && [hmCur isEqualToString:hmExp]) okCnt++;
        if ([relExp isEqualToString:@"保持真机"] || [relCur isEqualToString:relExp]) okCnt++;
        if ([unameExp isEqualToString:@"保持真机"] || [unameCur isEqualToString:unameExp]) okCnt++;

        NSString *detail = [NSString stringWithFormat:
            @"对齐 %d/6 · 内存 %@ → %@ · 机型 %@ / 主板 %@\n芯片 %@ · 内核 %@",
            okCnt, memOrig, memCur, ptCur, hmCur, famCur, relCur];
        [advRows addObject:bds_st_row(
            @"系统硬件与内核对齐（6 项）",
            detail,
            sysOn ? [NSString stringWithFormat:@"%d/6 · %@", okCnt, bds_diag_short_hits(&g_diagSysctl)] : @"已关",
            !sysOn ? @"off" : (okCnt == 6 ? @"ok" : @"warn"),
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofCPU", NO);
        uint64_t h = bds_diag_load64(&g_diagCPU.hits);
        int ncpu = 0, physcpu = 0;
        size_t nl = sizeof(ncpu), pl = sizeof(physcpu);
        sysctlbyname("hw.ncpu", &ncpu, &nl, NULL, 0);
        sysctlbyname("hw.physicalcpu", &physcpu, &pl, NULL, 0);
        [advRows addObject:bds_st_row(
            @"CPU 核数与芯片族",
            [NSString stringWithFormat:@"当前：%d 核 / %d 物理核", ncpu, physcpu],
            on ? bds_diag_short_hits(&g_diagCPU) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL stOn = cfgBool(@"spoofStatfs", NO);
        BOOL dlOn = cfgBool(@"spoofDlopen", NO);
        uint64_t h1 = bds_diag_load64(&g_diagStatfs.hits);
        uint64_t h2 = bds_diag_load64(&g_diagDlopen.hits);
        [advRows addObject:bds_st_row(
            @"C 层磁盘空间 & dlopen 反检测",
            [NSString stringWithFormat:@"statfs：%@（%@） · dlopen：%@（%@）",
                BDSOnOff(stOn), bds_diag_short_hits(&g_diagStatfs),
                BDSOnOff(dlOn), bds_diag_short_hits(&g_diagDlopen)],
            [NSString stringWithFormat:@"%llu 次", (unsigned long long)(h1 + h2)],
            (stOn || dlOn) ? @"ok" : @"off",
            (h1 + h2) > 0)];
    }
    {
        BOOL p1 = cfgBool(@"spoofPasteboard", NO), p2 = cfgBool(@"spoofLocation", NO);
        BOOL p3 = cfgBool(@"spoofUbiquity", NO), p4 = cfgBool(@"spoofPrivacyPermissions", NO);
        uint64_t totalH = bds_diag_load64(&g_diagPasteboard.hits) + bds_diag_load64(&g_diagLocation.hits)
                        + bds_diag_load64(&g_diagUbiquity.hits) + bds_diag_load64(&g_diagPrivacy.hits);
        [advRows addObject:bds_st_row(
            @"隐私沙盒 4 项（剪贴板/定位/iCloud/权限）",
            [NSString stringWithFormat:@"剪贴板 %@(%@) · 定位 %@(%@)\niCloud %@(%@) · 通讯录日历 %@(%@)",
                BDSOnOff(p1), bds_diag_short_hits(&g_diagPasteboard),
                BDSOnOff(p2), bds_diag_short_hits(&g_diagLocation),
                BDSOnOff(p3), bds_diag_short_hits(&g_diagUbiquity),
                BDSOnOff(p4), bds_diag_short_hits(&g_diagPrivacy)],
            [NSString stringWithFormat:@"%llu 次", (unsigned long long)totalH],
            (p1 || p2 || p3 || p4) ? @"ok" : @"off",
            totalH > 0)];
    }

    // ---- 四、王级 ----
    NSMutableArray<NSDictionary *> *kingRows = [NSMutableArray array];
    {
        BOOL on = cfgBool(@"spoofAdvertisingIdentifiers", NO);
        uint64_t h = bds_diag_load64(&g_diagAdvertising.hits);
        ASIdentifierManager *adManager = ASIdentifierManager.sharedManager;
        NSString *curIDFA = adManager.advertisingIdentifier.UUIDString ?: @"nil";
        NSInteger att = bds_realTrackingAuthorizationStatus();
        NSString *attText = att == 3 ? @"已授权" : att == 2 ? @"已拒绝" : att == 1 ? @"受限制" : att == 0 ? @"未决定" : @"不可用";
        [kingRows addObject:bds_st_row(
            @"广告标识（IDFA / ATT）",
            [NSString stringWithFormat:@"ATT：%@ · 当前：%@", attText, curIDFA],
            on ? bds_diag_short_hits(&g_diagAdvertising) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"spoofBaiduSDK", NO);
        uint64_t h = bds_diag_load64(&g_diagIDFV.hits) + bds_diag_load64(&g_diagBaiduSDK.hits);
        NSString *curIDFV = device.identifierForVendor.UUIDString ?: @"nil";
        NSUUID *realU = orig_identifierForVendor
            ? ((UUIDGetterIMP)orig_identifierForVendor)(device, @selector(identifierForVendor)) : device.identifierForVendor;
        NSString *realIDFV = realU.UUIDString ?: @"nil";
        [kingRows addObject:bds_st_row(
            @"百度身份与登录建档（IDFV / di）",
            [NSString stringWithFormat:@"IDFV：%@ → %@\n命中：IDFV(%@) · 百度SDK(%@)",
                realIDFV, curIDFV, bds_diag_short_hits(&g_diagIDFV), bds_diag_short_hits(&g_diagBaiduSDK)],
            on ? [NSString stringWithFormat:@"%llu 次", (unsigned long long)h] : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL scrOn = cfgBool(@"spoofBaiduTargetedScreen", NO);
        BOOL uaOn = cfgBool(@"spoofBaiduTargetedUA", NO);
        uint64_t h = bds_diag_load64(&g_diagBaiduTargeted.hits);
        NSDictionary *uaDbg = BDSpooferUADebugSnapshot();
        NSMutableString *detail = [NSMutableString stringWithFormat:
            @"开关：屏幕 %@ · UA %@ · 系统 %@ · 机型 %@ · Push %@ · 定向机型 %@",
            BDSOnOff(scrOn), BDSOnOff(uaOn),
            BDSOnOff(cfgBool(@"spoofBaiduTargetedSystem", NO)),
            BDSOnOff(cfgBool(@"spoofBaiduTargetedModel", NO)),
            BDSOnOff(cfgBool(@"spoofBaiduTargetedPush", NO)),
            cfgStr(@"targetedScreenHwMachine", @"未写")];
        if (uaDbg[@"屏幕. screenInfo 写入"]) {
            [detail appendFormat:@"\n屏幕写入：%@", uaDbg[@"屏幕. screenInfo 写入"]];
        }
        if (uaDbg[@"A. 输出 userAgent"]) {
            [detail appendFormat:@"\nUA 改后：%@", uaDbg[@"A. 输出 userAgent"]];
        } else if (!uaDbg.count) {
            [detail appendString:@"\n（本次启动尚未走到百度屏幕/UA 改写出口）"];
        }
        [kingRows addObject:bds_st_row(
            @"定向指纹 · 屏幕（含灵动岛）与 UA 改写",
            detail,
            (scrOn || uaOn) ? bds_diag_short_hits(&g_diagBaiduTargeted) : @"已关",
            (scrOn || uaOn) ? @"ok" : @"off",
            h > 0)];
    }
    {
        // 12.08.02：专门给「网址里的屏幕像素」一眼对照。
        // 样例字符串走同一套 bds_rewrite_screen_tokens，和真实请求改写相同。
        // 真机像素来自 UIScreen（不 hook）；抽中像素来自定向配置。
        BOOL scrOn = cfgBool(@"spoofBaiduTargetedScreen", NO);
        // nativeBounds 竖屏是 宽×高，和 ua 段「宽_高」一致。
        CGRect native = UIScreen.mainScreen.nativeBounds;
        NSInteger realW = (NSInteger)native.size.width;
        NSInteger realH = (NSInteger)native.size.height;
        NSInteger wantW = tg_px_w();
        NSInteger wantH = tg_px_h();
        NSString *sampleIn = @"750_1334_iphone_7.14.0.10_0";
        NSString *sampleOut = bds_rewrite_screen_tokens(sampleIn) ?: sampleIn;
        BOOL rewritten = scrOn && sampleOut.length && ![sampleOut isEqualToString:sampleIn];
        BOOL hookOuter = (bds_o_screen_dt1 != NULL) || (bds_o_screen_wk != NULL);
        BOOL hookInner = (bds_o_wk_load != NULL) || (bds_o_dt1 != NULL);
        NSString *verdict;
        NSString *state;
        if (!scrOn) {
            verdict = @"定向屏幕关着，网址不会改";
            state = @"off";
        } else if (rewritten && hookOuter) {
            verdict = @"改写已生效（样例已变，外层钩子已挂）";
            state = @"ok";
        } else if (rewritten && !hookOuter) {
            verdict = @"样例能改；外层钩子还没挂上（打开后等 1 秒再看）";
            state = @"warn";
        } else {
            verdict = @"定向屏幕开着，但样例没改成功";
            state = @"warn";
        }
        NSMutableString *urlDetail = [NSMutableString stringWithFormat:
            @"%@\n开关：%@\n真机像素：%ld_%ld（UIScreen，不改）\n抽中像素：%ld_%ld（写入 ua/cua）\n样例前：%@\n样例后：%@\n内层钩子：%@ · 外层钩子：%@",
            verdict,
            BDSOnOff(scrOn),
            (long)realW, (long)realH,
            (long)wantW, (long)wantH,
            sampleIn, sampleOut,
            hookInner ? @"已挂" : @"未挂",
            hookOuter ? @"已挂" : @"未挂"];
        [kingRows addObject:bds_st_row(
            @"屏幕网址 ua/cua 像素改写",
            urlDetail,
            rewritten ? [NSString stringWithFormat:@"%ld_%ld", (long)wantW, (long)wantH] : @"未改",
            state,
            rewritten)];
    }

    // ---- 五、神级 ----
    NSMutableArray<NSDictionary *> *godRows = [NSMutableArray array];
    {
        BOOL cuidOn = cfgBool(@"cuidIsolation", NO);
        NSUInteger childCnt = BDSCuidEnabledChildCount(g_config);
        bds_cuidEnsureSlots();
        NSString *mainCuid = g_cuidSlots[@"cuid"];
        BOOL cloned = NO, hasClonedCheck = NO;
        Class c = objc_getClass("BBACuidSDK");
        if (c && [c respondsToSelector:NSSelectorFromString(@"isDeviceCloned")]) {
            @try {
                cloned = ((BOOL(*)(id, SEL))[c methodForSelector:NSSelectorFromString(@"isDeviceCloned")])
                         (c, NSSelectorFromString(@"isDeviceCloned"));
                hasClonedCheck = YES;
            } @catch (NSException *e) { (void)e; }
        }
        NSString *state = cloned ? @"warn" : (cuidOn ? @"ok" : @"off");
        NSString *detail = [NSString stringWithFormat:
            @"总开关 %@ · 子项 %lu/5 · 本次重置 %@\n主 CUID：len=%lu %@\nisDeviceCloned：%@",
            BDSOnOff(cuidOn), (unsigned long)childCnt,
            g_cuidResetRanThisLaunch ? @"已清空重生" : @"沿用已锁值",
            (unsigned long)mainCuid.length,
            mainCuid.length ? (mainCuid.length > 22 ? [[mainCuid substringToIndex:22] stringByAppendingString:@"…"] : mainCuid) : @"(尚未捕获)",
            hasClonedCheck ? (cloned ? @"YES ★被判克隆" : @"NO（正常）") : @"(未加载)"];
        [godRows addObject:bds_st_row(
            @"设备标识(CUID) 五件套隔离",
            detail,
            cuidOn ? [NSString stringWithFormat:@"%lu/5 子项", (unsigned long)childCnt] : @"已关",
            state,
            mainCuid.length > 0 || g_cuidResetRanThisLaunch)];
    }
    {
        BOOL on = cfgBool(@"blockLaunchTimeUpload", YES);
        uint64_t h = bds_diag_load64(&g_diagBlockLaunchTime.hits);
        [godRows addObject:bds_st_row(
            @"拦截启动时间上报",
            on ? @"已拦截 BBALaunchDeviceInfoDBHelper 历史启动记录上报" : @"已关闭（放行启动历史上传）",
            on ? bds_diag_short_hits(&g_diagBlockLaunchTime) : @"已关",
            on ? @"ok" : @"off",
            h > 0)];
    }
    {
        BOOL on = cfgBool(@"blockStatCashTelemetry", NO);
        [godRows addObject:bds_st_row(
            @"阻止金额 / 提现统计上报",
            on ? @"已开启（原生 + WebView 实时拦截 zpblog 10290 金额与提现埋点）" : @"已关闭（实时放行，打开即刻生效）",
            on ? @"已开" : @"已关",
            on ? @"ok" : @"off",
            NO)];
    }

    // ---- 六、禁区 ----
    NSMutableArray<NSDictionary *> *forbRows = [NSMutableArray array];
    NSUInteger forbOnCount = 0;
    {
        BOOL jbOn = cfgBool(@"bypassJailbreakDetect", NO);
        if (jbOn) forbOnCount++;
        uint64_t h = bds_diag_load64(&g_diagDyld.hits) + bds_diag_load64(&g_diagCFiles.hits)
                   + bds_diag_load64(&g_diagObjCJailbreak.hits) + bds_diag_load64(&g_diagBundles.hits);
        [forbRows addObject:bds_st_row(
            @"防越狱检测（C 文件 / dyld / ObjC / Bundle）",
            jbOn ? [NSString stringWithFormat:@"⚠ 禁区已开！dyld(%@) C文件(%@) ObjC(%@) Bundle(%@)",
                    bds_diag_short_hits(&g_diagDyld), bds_diag_short_hits(&g_diagCFiles),
                    bds_diag_short_hits(&g_diagObjCJailbreak), bds_diag_short_hits(&g_diagBundles)]
                 : @"已关 · 未安装越狱钩子（安全）",
            jbOn ? @"⚠ 已开" : @"已关",
            jbOn ? @"warn" : @"off",
            h > 0)];
    }
    NSArray<NSDictionary *> *forbRest = @[
        @{@"key": @"spoofKeychain", @"name": @"Keychain 拦截", @"val": [NSValue valueWithPointer:&g_diagKeychain]},
        @{@"key": @"spoofAppGroup", @"name": @"App Group 隔离", @"val": [NSValue valueWithPointer:&g_diagAppGroup]},
        @{@"key": @"spoofWebKitCookie", @"name": @"WebKit Cookie 过滤", @"val": [NSValue valueWithPointer:&g_diagWebKitCookie]},
        @{@"key": @"spoofUserAgent", @"name": @"自定义 User-Agent", @"val": [NSValue valueWithPointer:&g_diagUserAgent]},
    ];
    for (NSDictionary *fr in forbRest) {
        BOOL on = cfgBool(fr[@"key"], NO);
        if (on) forbOnCount++;
        BDSDiagCounter *ctr = (BDSDiagCounter *)[fr[@"val"] pointerValue];
        uint64_t h = bds_diag_load64(&ctr->hits);
        [forbRows addObject:bds_st_row(
            fr[@"name"],
            on ? [NSString stringWithFormat:@"⚠ 禁区已开！命中 %@", bds_diag_short_hits(ctr)] : @"已关 · 未挂载钩子（安全）",
            on ? @"⚠ 已开" : @"已关",
            on ? @"warn" : @"off",
            h > 0)];
    }

    // ---- 七、辅助工具 ----
    NSString *swipeDiag = [BDSSwipeDiagnostics() stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSArray<NSDictionary *> *toolRows = @[
        bds_st_row(
            @"播放页自动上滑",
            swipeDiag.length ? swipeDiag : @"自动上滑尚未触发记录",
            g_bdsSwipeOn ? @"运行中" : @"已关",
            g_bdsSwipeOn ? @"ok" : @"off",
            swipeDiag.length > 0 && g_bdsSwipeOn),
    ];

    NSArray<NSDictionary *> *tiers = BDSTierDefinitions();
    NSArray<NSDictionary *> *sections = @[
        @{@"id": @"basic",     @"title": @"一、基础", @"badge": BDSTierBadgeText(g_config, tiers[0]), @"risk": @NO,  @"rows": basicRows},
        @{@"id": @"medium",    @"title": @"二、中级", @"badge": BDSTierBadgeText(g_config, tiers[1]), @"risk": @NO,  @"rows": mediumRows},
        @{@"id": @"advanced",  @"title": @"三、高级", @"badge": BDSTierBadgeText(g_config, tiers[2]), @"risk": @NO,  @"rows": advRows},
        @{@"id": @"king",      @"title": @"四、王级", @"badge": BDSTierBadgeText(g_config, tiers[3]), @"risk": @NO,  @"rows": kingRows},
        @{@"id": @"god",       @"title": @"五、神级", @"badge": BDSTierBadgeText(g_config, tiers[4]), @"risk": @NO,  @"rows": godRows},
        @{@"id": @"forbidden", @"title": @"六、禁区", @"badge": BDSTierBadgeText(g_config, tiers[5]), @"risk": @YES, @"rows": forbRows},
        @{@"id": @"tools",     @"title": @"七、辅助工具", @"badge": g_bdsSwipeOn ? @"上滑开" : @"待命", @"risk": @NO, @"rows": toolRows},
    ];

    NSUInteger warnCount = 0, hitRowCount = 0;
    for (NSDictionary *sec in sections) {
        for (NSDictionary *row in sec[@"rows"]) {
            if ([row[@"state"] isEqualToString:@"warn"]) warnCount++;
            if ([row[@"hasHit"] boolValue]) hitRowCount++;
        }
    }

    NSString *verdictTitle = warnCount == 0
        ? @"✓ 六级自检正常 · 禁区全关 · 对齐通过"
        : [NSString stringWithFormat:@"⚠ 发现 %lu 项需要关注（含禁区已开 %lu）", (unsigned long)warnCount, (unsigned long)forbOnCount];
    NSString *verdictSub = [NSString stringWithFormat:@"%@ · 命中 %lu 项 · 异常 %lu 项 · UDID %@",
        BDSConfigLead(), (unsigned long)hitRowCount, (unsigned long)warnCount,
        bds_udid_value().length ? bds_udid_value() : @"未生成"];

    // 导出纯文本报告（复制 / 分享 TXT 共用，严格按六级顺序排版）
    NSMutableString *plain = [NSMutableString string];
    [plain appendFormat:@"【卐解 12.08.02 六级诊断自检报告】\n结论：%@\n摘要：%@\n%@\n",
        verdictTitle, verdictSub, BDSConfigRest()];
    for (NSDictionary *sec in sections) {
        [plain appendFormat:@"\n========== %@（%@）==========\n", sec[@"title"], sec[@"badge"]];
        for (NSDictionary *row in sec[@"rows"]) {
            NSString *mark = [row[@"state"] isEqualToString:@"warn"] ? @"⚠"
                           : ([row[@"state"] isEqualToString:@"ok"] ? @"✓" : @"○");
            [plain appendFormat:@"%@ %@ [%@]\n  %@\n",
                mark, row[@"name"], row[@"right"],
                [row[@"detail"] stringByReplacingOccurrencesOfString:@"\n" withString:@"\n  "]];
        }
    }
    [plain appendString:BDSAlignmentSelfCheck()];
    if (cfgBool(@"spoofBaiduSDK", NO)) {
        [plain appendString:@"\n"];
        [plain appendString:bds_cuidDiagnosticsString()];
    }

    return @{
        @"verdictTitle": verdictTitle,
        @"verdictSubtitle": verdictSub,
        @"verdictWarn": @(warnCount > 0),
        @"sections": sections,
        @"plainText": plain,
    };
}

- (void)showPublicAPITest {
    UIDevice *device = UIDevice.currentDevice;
    NSProcessInfo *process = NSProcessInfo.processInfo;
    UIScreen *screen = UIScreen.mainScreen;

    typedef NSString *(*StringGetterIMP)(id, SEL);
    typedef NSUUID *(*UUIDGetterIMP)(id, SEL);
    typedef unsigned long long (*MemoryGetterIMP)(id, SEL);
    typedef CGRect (*BoundsGetterIMP)(id, SEL);
    typedef CGFloat (*ScaleGetterIMP)(id, SEL);

    NSString *currentVersion = device.systemVersion ?: @"nil";
    NSString *realVersion = orig_systemVersion
        ? ((StringGetterIMP)orig_systemVersion)(device, @selector(systemVersion)) : currentVersion;
    NSString *currentName = device.name ?: @"nil";
    NSString *realName = orig_name ? ((StringGetterIMP)orig_name)(device, @selector(name)) : currentName;
    NSString *currentIDFV = device.identifierForVendor.UUIDString ?: @"nil";
    NSUUID *realUUID = orig_identifierForVendor
        ? ((UUIDGetterIMP)orig_identifierForVendor)(device, @selector(identifierForVendor)) : device.identifierForVendor;
    NSString *realIDFV = realUUID.UUIDString ?: @"nil";
    ASIdentifierManager *adManager = ASIdentifierManager.sharedManager;
    NSString *currentIDFA = adManager.advertisingIdentifier.UUIDString ?: @"nil";
    NSUUID *realAdUUID = orig_advertisingIdentifier
        ? ((UUIDGetterIMP)orig_advertisingIdentifier)(adManager, @selector(advertisingIdentifier))
        : adManager.advertisingIdentifier;
    NSString *realIDFA = realAdUUID.UUIDString ?: @"nil";
    NSInteger attStatus = bds_realTrackingAuthorizationStatus();
    NSString *attText = attStatus == 3 ? @"已授权" :
                        attStatus == 2 ? @"已拒绝" :
                        attStatus == 1 ? @"受限制" :
                        attStatus == 0 ? @"未决定" : @"不可用";
    NSString *currentProcess = process.operatingSystemVersionString ?: @"nil";
    NSString *realProcess = orig_operatingSystemVersionString
        ? ((StringGetterIMP)orig_operatingSystemVersionString)(process, @selector(operatingSystemVersionString)) : currentProcess;
    unsigned long long currentMemory = process.physicalMemory / (1024ULL * 1024ULL);
    unsigned long long realMemory = orig_physicalMemory
        ? ((MemoryGetterIMP)orig_physicalMemory)(process, @selector(physicalMemory)) / (1024ULL * 1024ULL) : currentMemory;
    CGRect currentBounds = screen.bounds;
    CGRect realBounds = orig_bounds ? ((BoundsGetterIMP)orig_bounds)(screen, @selector(bounds)) : currentBounds;
    CGFloat currentScale = screen.scale;
    CGFloat realScale = orig_scale ? ((ScaleGetterIMP)orig_scale)(screen, @selector(scale)) : currentScale;

    // 时区：真值走保存下来的原函数，当前值走正常调用（会命中我们的钩子）
    NSString *realTimeZone = @"(未知)";
    if (orig_localTimeZone) {
        NSTimeZone *tz = ((NSTimeZone *(*)(id, SEL))orig_localTimeZone)(NSTimeZone.class, @selector(localTimeZone));
        if (tz) realTimeZone = [NSString stringWithFormat:@"%@ (UTC%+ld)", tz.name, (long)(tz.secondsFromGMT / 3600)];
    }
    NSTimeZone *curTZ = NSTimeZone.localTimeZone;
    NSString *currentTimeZone = curTZ ? [NSString stringWithFormat:@"%@ (UTC%+ld)", curTZ.name, (long)(curTZ.secondsFromGMT / 3600)] : @"(未知)";

    // Wi-Fi SSID：真值走原函数（可能为 nil，表示当前不在 Wi-Fi 或系统限制）
    NSString *realSSID = @"(无 / 未连接)";
    NSString *realBSSID = @"(无 / 未连接)";
    if (orig_CNCopyCurrentNetworkInfo) {
        CFDictionaryRef realInfo = orig_CNCopyCurrentNetworkInfo(kCNNetworkInfoKeySSID);
        if (realInfo) {
            NSString *s = (__bridge NSString *)CFDictionaryGetValue(realInfo, kCNNetworkInfoKeySSID);
            if ([s isKindOfClass:NSString.class] && s.length) realSSID = s;
            NSString *b = (__bridge NSString *)CFDictionaryGetValue(realInfo, kCNNetworkInfoKeyBSSID);
            if ([b isKindOfClass:NSString.class] && b.length) realBSSID = b;
            CFRelease(realInfo);
        }
    }
    NSString *currentSSID = @"(无 / 未连接)";
    NSString *currentBSSID = @"(无 / 未连接)";
    {
        CFDictionaryRef info = CNCopyCurrentNetworkInfo(kCNNetworkInfoKeySSID);
        if (info) {
            NSString *s = (__bridge NSString *)CFDictionaryGetValue(info, kCNNetworkInfoKeySSID);
            if ([s isKindOfClass:NSString.class] && s.length) currentSSID = s;
            NSString *b = (__bridge NSString *)CFDictionaryGetValue(info, kCNNetworkInfoKeyBSSID);
            if ([b isKindOfClass:NSString.class] && b.length) currentBSSID = b;
            CFRelease(info);
        }
    }

    // 开机时间：两条路都要看一眼，确认它们给出同一个运行时长。
    //   路A sysctl  kern.boottime   -> 开机时刻（绝对时间）
    //   路B NSProcessInfo.systemUptime -> 已运行秒数（相对时长）
    // 两者本质是同一事实：当前时间 − 开机时刻 = 已运行秒数。
    NSString *bootRealText = @"(未取到)";
    NSString *bootFakeText = @"(未启用)";
    NSString *bootConsistent = @"—";
    {
        // 两条路各自的口径要分清：
        //   墙钟时长 = 当前时间 − 开机时刻            （kern.boottime 那条路）
        //   清醒时长 = systemUptime                   （休眠不走）
        // 二者天然差一个累计休眠时长，所以不能用同一个数值比较。
        // 正确的比较对象：App 从 systemUptime 读到的值，应当等于
        //                 真实清醒时长 + g_uptimeAddOffset
        NSTimeInterval wallUp = bds_wall_uptime_now();
        NSTimeInterval realSysUp = bds_real_awake_uptime();   // 与偏移计算同一口径
        bootRealText = [NSString stringWithFormat:@"墙钟 %@ / 清醒 %@",
                        bds_format_duration(wallUp), bds_format_duration(realSysUp)];

        if (cfgBool(@"spoofBootTime", NO)) {
            NSTimeInterval fakeUp = 0, fromBoot = 0;
            double delta = bds_boot_consistency_delta(&fakeUp, &fromBoot);
            bootFakeText = [NSString stringWithFormat:@"%@（开机时刻推算 %@，钩子加数 %@）",
                            bds_format_duration(fakeUp), bds_format_duration(fromBoot),
                            bds_format_duration(g_uptimeAddOffset)];
            if (delta < 0) {
                bootConsistent = @"无法比较（读不到开机时刻）";
            } else if (delta < 120) {
                bootConsistent = [NSString stringWithFormat:@"是（差 %.0f 秒）", delta];
            } else {
                bootConsistent = [NSString stringWithFormat:@"否（差 %.0f 秒 = %.1f 天）",
                                  delta, delta / 86400.0];
            }
        }
    }

    // 本地 IP：真值直接问内核（绕过钩子）；当前值走 getifaddrs，也就是百度读到的。
    // 总一键抽过就报那个内网地址。没抽过，当前是无地址。
    NSString *realLocalIP = bds_real_lan_ip();
    NSString *currentLocalIP = bds_current_lan_ip();
    NSString *cfgLocalIP = cfgStr(@"localIP", @"");
    NSString *cfgLocalText = cfgLocalIP.length ? cfgLocalIP : @"(未抽到，返回空)";

    NSString *message = [NSString stringWithFormat:
        @"状态：%@\n\n"
         @"iOS\n原始 %@\n配置 %@ (%@)\n当前 %@\n\n"
         @"设备名称\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"IDFV\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"IDFA / ATT\n原始 %@\n配置 %@\n当前 %@\nATT %@\n\n"
         @"NSProcessInfo\n原始 %@\n当前 %@\n\n"
         @"内存(MB)\n原始 %llu\n配置 %ld\n当前 %llu\n\n"
         @"屏幕(points / scale)\n原始 %.0fx%.0f / %.2f\n配置 %ldx%ld / %ld\n当前 %.0fx%.0f / %.2f\n\n"
         @"时区\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"Wi-Fi SSID\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"Wi-Fi 路由器地址\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"本地 IP\n原始 %@\n配置 %@\n当前 %@\n\n"
         @"蜂窝\n原始 %@\n当前 %@\n\n"
         @"开机时间\n真机 %@\n配置偏移 %@\nApp 实际读到 %@\n两条路一致 %@",
        cfgBool(@"enabled", NO) ? @"基础功能已开启" : @"基础功能已关闭",
        realVersion, cfgStr(@"systemVersion", @"15.4.1"), cfgStr(@"systemBuild", @"19E258"), currentVersion,
        realName, cfgStr(@"deviceName", @"iPhone"), currentName,
        realIDFV, cfgStr(@"idfv", @"A1B2C3D4-E5F6-7890-ABCD-EF1234567890"), currentIDFV,
        realIDFA, cfgStr(@"idfa", @"FEDCBA98-7654-3210-FEDC-BA9876543210"), currentIDFA, attText,
        realProcess, currentProcess,
        realMemory, (long)cfgInt(@"memorySize", 4096), currentMemory,
        CGRectGetWidth(realBounds), CGRectGetHeight(realBounds), realScale,
        (long)cfgInt(@"screenWidth", 375), (long)cfgInt(@"screenHeight", 667), (long)cfgInt(@"screenScale", 2),
        CGRectGetWidth(currentBounds), CGRectGetHeight(currentBounds), currentScale,
        realTimeZone, cfgStr(@"localTimeZone", @"Asia/Shanghai"), currentTimeZone,
        realSSID, (cfgStr(@"wifiSSID", @"").length ? cfgStr(@"wifiSSID", @"") : @"(未配置，返回空)"), currentSSID,
        realBSSID, (BDSBSSIDLooksReal(cfgStr(@"wifiBSSID", @"")) ? cfgStr(@"wifiBSSID", @"") : @"(未配置)"), currentBSSID,
        realLocalIP, cfgLocalText, currentLocalIP,
        bds_radio_seen(YES), bds_radio_seen(NO),
        bootRealText,
        bds_format_duration((NSTimeInterval)cfgInt(@"bootTimeOffsetSeconds", 0)),
        bootFakeText,
        bootConsistent];

    NSMutableString *advanced = [NSMutableString stringWithString:@"\n\n--- 高级功能 ---"];

    NSUInteger hookedCount = 0;
    [g_baiduLock lock];
    hookedCount = g_baiduHookedKeys.count;
    [g_baiduLock unlock];
    [advanced appendFormat:@"\n百度SDK：%@（已挂钩 %lu 处）",
        cfgBool(@"spoofBaiduSDK", NO) ? @"开" : @"关",
        (unsigned long)hookedCount];

    [advanced appendFormat:@"\nsysctlbyname：%@", cfgBool(@"spoofSysctl", NO) ? @"开" : @"关"];
    if (cfgBool(@"spoofSysctl", NO)) {
        char buf[64] = {0};
        size_t len = sizeof(buf);
        if (sysctlbyname("hw.machine", buf, &len, NULL, 0) == 0) {
            [advanced appendFormat:@"\n  hw.machine：%s", buf];
        }
        len = sizeof(buf); memset(buf, 0, sizeof(buf));
        if (sysctlbyname("kern.osversion", buf, &len, NULL, 0) == 0) {
            [advanced appendFormat:@"\n  kern.osversion：%s", buf];
        }
    }

    [advanced appendFormat:@"\nKeychain 拦截：%@", cfgBool(@"spoofKeychain", NO) ? @"开" : @"关"];

    [advanced appendFormat:@"\nUser-Agent：%@", cfgBool(@"spoofUserAgent", NO) ? @"开" : @"关"];
    if (cfgBool(@"spoofUserAgent", NO)) {
        WKWebView *wv = [[WKWebView alloc] init];
        NSString *ua = [wv performSelector:@selector(customUserAgent)];
        [advanced appendFormat:@"\n  WKWebView getter：%@", ua ?: @"nil（App未设置）"];
    }

    [advanced appendFormat:@"\n越狱绕过：%@", cfgBool(@"bypassJailbreakDetect", NO) ? @"开" : @"关"];
    if (cfgBool(@"bypassJailbreakDetect", NO)) {
        // B: 镜像名过滤自检
        if (orig_dyld_get_image_name) {
            uint32_t count = _dyld_image_count();
            int suspicious = 0;
            for (uint32_t i = 0; i < count; i++) {
                const char *orig = orig_dyld_get_image_name(i);
                if (orig && bds_c_should_hide_image(orig)) suspicious++;
            }
            [advanced appendFormat:@"\n  镜像名过滤：隐藏 %u 个可疑镜像", suspicious];
        }
        uint64_t cHits = bds_diag_load64(&g_diagCFiles.hits);
        uint64_t cBlocked = bds_diag_load64(&g_diagCFiles.blocked);
        if (cHits == 0) {
            [advanced appendFormat:@"\n  C函数检测：尚未命中"];
        } else if (cBlocked == 0) {
            [advanced appendFormat:@"\n  C函数检测：已接上，命中 %llu 次、拦截 0 次", (unsigned long long)cHits];
        } else {
            [advanced appendFormat:@"\n  C函数检测：已拦截 %llu 次 / 命中 %llu 次", (unsigned long long)cBlocked, (unsigned long long)cHits];
        }
        if (g_bdsRebindFailures > 0) {
            [advanced appendFormat:@"\n  GOT 替换：%d 个镜像未接上（最近错误码 %d）", g_bdsRebindFailures, (int)g_bdsLastRebindFailure];
        } else {
            [advanced appendFormat:@"\n  GOT 替换：未发现失败"];
        }
        NSArray *frameworks = [NSBundle allFrameworks];
        BDSAppendDiagLine(advanced, @"  ObjC 文件 / URL", &g_diagObjCJailbreak);
        [advanced appendFormat:@"\n  NSBundle过滤：%lu 个 framework", (unsigned long)frameworks.count];
    }

    [advanced appendFormat:@"\n--- 反关联增强 ---"];
    [advanced appendFormat:@"\nWiFi 隐藏：%@", cfgBool(@"spoofWiFi", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n本地 IP：%@", cfgBool(@"spoofLocalIP", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\nApp Group：%@", cfgBool(@"spoofAppGroup", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n剪贴板：%@", cfgBool(@"spoofPasteboard", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n启动时间：%@", cfgBool(@"spoofBootTime", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\nCPU 参数：%@", cfgBool(@"spoofCPU", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n定位保护：%@", cfgBool(@"spoofLocation", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n代理设置隐藏：%@", cfgBool(@"spoofProxyDetection", YES) ? @"开" : @"关"];
    if (cfgBool(@"spoofBootTime", NO)) {
        struct timeval bt;
        size_t btLen = sizeof(bt);
        if (sysctlbyname("kern.boottime", &bt, &btLen, NULL, 0) == 0) {
            NSDate *bootDate = [NSDate dateWithTimeIntervalSince1970:bt.tv_sec];
            NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
            fmt.dateFormat = @"yyyy-MM-dd HH:mm:ss";
            [advanced appendFormat:@"\n  伪造启动时间：%@", [fmt stringFromDate:bootDate]];
        }
    }
    if (cfgBool(@"spoofCPU", NO)) {
        int ncpu = 0; size_t ncpuLen = sizeof(ncpu);
        int physcpu = 0; size_t physLen = sizeof(physcpu);
        sysctlbyname("hw.ncpu", &ncpu, &ncpuLen, NULL, 0);
        sysctlbyname("hw.physicalcpu", &physcpu, &physLen, NULL, 0);
        [advanced appendFormat:@"\n  CPU：%d 核 / %d 物理核", ncpu, physcpu];
    }
    [advanced appendFormat:@"\n磁盘剩余空间：%@", cfgBool(@"spoofStatfs", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\ndlopen 反检测：%@", cfgBool(@"spoofDlopen", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\niCloud 容器：%@", cfgBool(@"spoofUbiquity", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n隐私权限拒绝：%@", cfgBool(@"spoofPrivacyPermissions", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\nWebKit Cookie：%@", cfgBool(@"spoofWebKitCookie", NO) ? @"开" : @"关"];
    [advanced appendFormat:@"\n电池电量：%@", cfgBool(@"spoofBattery", NO) ? @"开" : @"关"];
    if (cfgBool(@"spoofBattery", NO)) {
        float level = bds_battery_level();
        NSInteger shown = (NSInteger)lroundf(level * 100.0f);
        NSInteger base = cfgInt(@"batteryBasePct", 0);
        NSInteger floor = cfgInt(@"batteryFloorPct", 8);
        NSInteger active = cfgInt(@"batterySecondsPerPct", 0);
        NSInteger idle = cfgInt(@"batteryIdleSecondsPerPct", 0);
        [advanced appendFormat:@"\n  当前 %ld%%，今天起始 %ld%%，当天下限 %ld%%",
            (long)shown, (long)base, (long)floor];
        if (active > 0 && idle > 0) {
            [advanced appendFormat:@"\n  每天第一次打开重抽电量。开着大约每 %ld 分钟掉 1%%，关掉大约每 %ld 分钟掉 1%%",
                (long)((active + 30) / 60), (long)((idle + 30) / 60)];
        }
        [advanced appendString:@"\n  充电状态：未充电"];
    }
    bds_install_hook_ad();
    [advanced appendFormat:@"\n已装 App（系统来问时按这份回答）：%@", bds_install_summary()];
    if (!orig_getInstallList) {
        [advanced appendString:@"\n  广告来问：方法还没出现，看不到有没有在读"];
    } else {
        uint64_t asks = bds_diag_load64(&g_diagInstallList.hits);
        if (asks == 0) {
            [advanced appendString:@"\n  广告来问：这次打开还没来问"];
        } else {
            [advanced appendFormat:@"\n  广告来问：已来问 %llu 次", (unsigned long long)asks];
        }
    }
    bds_probe_hook();
    if (!g_probeHooked) {
        if (!objc_getClass("BaiduMobProbeManager")) {
            [advanced appendString:@"\n  探测：类还没出现"];
        } else {
            [advanced appendString:@"\n  探测：类在，方法没对上"];
        }
    } else {
        uint64_t probeAsks = bds_diag_load64(&g_diagProbe.hits);
        if (probeAsks == 0) {
            [advanced appendString:@"\n  探测：这次打开还没来问"];
        } else {
            [advanced appendFormat:@"\n  探测：已来问 %llu 次", (unsigned long long)probeAsks];
        }
    }
    [advanced appendString:bds_install_verify_text()];
    [advanced appendFormat:@"\n  系统问过：%@", bds_scheme_ask_summary()];

    message = [message stringByAppendingString:BDSAlignmentSelfCheck()];
    message = [message stringByAppendingString:advanced];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIViewController *presenter = BDSTopController();
        if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"公开 API 返回值"
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"复制结果" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            [self copyDiagnosticText:message];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"分享 TXT" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            (void)action;
            [self shareDiagnosticText:message];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
            (void)action;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ [self showSelfTest]; });
        }]];
        [presenter presentViewController:alert animated:YES completion:nil];
    });
}

- (void)showDeviceIDProbe {
    NSMutableString *m = [NSMutableString string];
    [m appendString:@"【只读探针 · 不 hook、不改任何值】\n"
                  "直接调用 App 真实读取方法，抓真实 CUID 明文。\n"
                  "操作：新容器一键随机 → 杀进程 → Crane 开容器 → 登新号 → 回这里 → 分享 TXT。\n"
                  "重点：[BBACuidSDK] +cuid 的 len 必须=51 且无空格。"];

    // 零、补丁状态：CUID 容器隔离（清空共享钥匙串 + 自然重生 + 锁定）
    if (cfgBool(@"spoofBaiduSDK", NO)) {
        [m appendString:bds_cuidDiagnosticsString()];
    }

    // 一、核心：BBACuidSDK 全部只读类方法（不过滤，抓全）
    [m appendString:@"\n\n========== 一、CUID 主出口：BBACuidSDK（Swift 真实类）=========="];
    bds_probe_enum_class_methods(m, @"BBACuidSDK", nil);
    {
        Class c = objc_getClass("BBACuidSDK");
        if (c && [c respondsToSelector:NSSelectorFromString(@"isDeviceCloned")]) {
            @try {
                BOOL cloned = ((BOOL(*)(id, SEL))[c methodForSelector:NSSelectorFromString(@"isDeviceCloned")])
                              (c, NSSelectorFromString(@"isDeviceCloned"));
                [m appendFormat:@"\n  +isDeviceCloned = %@",
                    cloned ? @"YES ★被判定克隆/多开" : @"NO（未克隆，正常）"];
            } @catch (NSException *e) {
                [m appendFormat:@"\n  +isDeviceCloned = [异常 %@]", e.name];
            }
        } else {
            [m appendString:@"\n  +isDeviceCloned = (无此方法)"];
        }
    }

    // 二、统计 SDK 对照
    [m appendString:@"\n\n========== 二、BaiduMobStat / MTJ（统计 SDK 对照）=========="];
    bds_probe_enum_instance_methods(m, @"BaiduMobStat",
        @[@"defaultStatisticService", @"sharedInstance", @"sharedStatistic", @"sharedStatisticService"],
        @[@"cuid", @"deviceid", @"utdid", @"testdevice"]);
    bds_probe_enum_class_methods(m, @"BaiduMtjCuidSDK", @[@"cuid", @"deviceid", @"utdid"]);
    bds_probe_enum_class_methods(m, @"BaiduMTJNewCUID", @[@"cuid", @"deviceid", @"utdid"]);
    bds_probe_enum_class_methods(m, @"PPACUID", @[@"cuid", @"deviceid", @"utdid"]);

    // 三、UTDID（阿里 UTDID SDK，真实类 UTDIDMain 等）
    [m appendString:@"\n\n========== 三、UTDID（阿里 UTDID，真实类 UTDIDMain）=========="];
    bds_probe_enum_class_methods(m, @"UTDIDMain", @[@"utdid", @"deviceid", @"uuid", @"device"]);
    bds_probe_enum_class_methods(m, @"UTDIDHelper", @[@"utdid", @"deviceid", @"uuid", @"device"]);
    bds_probe_enum_class_methods(m, @"UTDIDData", @[@"utdid", @"deviceid", @"uuid", @"device"]);

    // 四、列出所有类名含 CUID/UTDID/DeviceID 的类及其无参类方法名（只列名，不调用），帮定位遗漏出口
    [m appendString:@"\n\n========== 四、相关类清单（方法名仅列出，不调用）=========="];
    {
        int numClasses = objc_getClassList(NULL, 0);
        Class *classes = (Class *)calloc((unsigned)MAX(numClasses, 1), sizeof(Class));
        numClasses = objc_getClassList(classes, numClasses);
        NSArray *kw = @[@"cuid", @"utdid", @"deviceid", @"deviceidentifier"];
        int shown = 0;
        for (int i = 0; i < numClasses && shown < 45; i++) {
            const char *cn = class_getName(classes[i]);
            if (!cn) continue;
            NSString *cname = [NSString stringWithUTF8String:cn];
            NSString *lc = cname.lowercaseString;
            BOOL hit = NO;
            for (NSString *k in kw) if ([lc containsString:k]) { hit = YES; break; }
            if (!hit) continue;
            unsigned int mn = 0;
            Method *mms = class_copyMethodList(object_getClass(classes[i]), &mn);
            NSMutableArray *names = [NSMutableArray array];
            for (unsigned j = 0; j < mn; j++) {
                NSString *sn = NSStringFromSelector(method_getName(mms[j]));
                if (![sn containsString:@":"]) [names addObject:[NSString stringWithFormat:@"+%@", sn]];
            }
            free(mms);
            [m appendFormat:@"\n%@ : %@", cname,
                names.count ? [names componentsJoinedByString:@", "] : @"(无无参类方法)"];
            shown++;
        }
        free(classes);
    }

    UIViewController *presenter = BDSTopController();
    if (!presenter || [presenter isKindOfClass:UIAlertController.class]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"设备标识实测（只读）"
                                                                       message:m
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"复制结果" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            (void)a; [self copyDiagnosticText:m];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"分享 TXT" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            (void)a; [self shareDiagnosticText:m];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            (void)a;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ [self showSelfTest]; });
        }]];
        [presenter presentViewController:alert animated:YES completion:nil];
    });
}

@end

static void BDSInstallUI(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification
                        object:nil
                         queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *note) {
            (void)note;
            // 从卍解返回百度时同步它刚写入的机型、系统和定向参数。
            loadConfig();
            [[BDSUIController shared] attachButton];
        }];
        // 主窗口一出现就挂载（开屏广告结束后 keyWindow 会切换，这里也能重新置顶）。
        [nc addObserverForName:UIWindowDidBecomeKeyNotification
                        object:nil
                         queue:NSOperationQueue.mainQueue
                    usingBlock:^(NSNotification *note) {
            (void)note;
            [[BDSUIController shared] attachButton];
        }];
        // 启动阶段多次重试，覆盖开屏广告/引导弹窗占用的时间窗。
        for (NSNumber *delay in @[@0.8, @2.0, @5.0, @8.0, @12.0]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [[BDSUIController shared] attachButton];
            });
        }
    });
}


#import "Shared/BDSCashTelemetryBlocker.h"

static void bds_push_cash_js(UIView *view, NSString *js) {
    if (!view) return;
    if ([view isKindOfClass:WKWebView.class]) {
        [(WKWebView *)view evaluateJavaScript:js completionHandler:nil];
    }
    for (UIView *sub in view.subviews) bds_push_cash_js(sub, js);
}

static void BDSPushCashSwitchToWebViews(BOOL on) {
    NSString *js = [NSString stringWithFormat:@"window.__bdsBlockStatCashTelemetry=%@;", on ? @"true" : @"false"];
    for (UIWindow *window in UIApplication.sharedApplication.windows) bds_push_cash_js(window, js);
}

#pragma mark - 【九、入口构造】constructor 启动初始化与按需挂钩

#ifndef BDS_CONFIG_TESTING
__attribute__((constructor))
#endif
static void bds_initialize() {
    @autoreleasepool {
        // 先加载配置
        loadConfig();

        NSString *bundleID = [NSBundle mainBundle].bundleIdentifier;
        if (![bundleID isEqualToString:@"com.baidu.BaiduMobileInfo"]) return;

        // 配置入口始终安装
        BDSInstallUI();
        BDSSwipeArmIfEnabled();
        BDSInstallContainerUDID();

        // 金额上报不跟基础功能总开关。钩子始终装上，每次请求读自己的开关。
        // 关掉立刻放行；再打开也不用重启。已经打开的网页同步这个开关。
        BDSCashTelemetrySwitchProvider = BDSCashTelemetrySwitchEnabled;
        BDSInstallCashTelemetryBlocking();
        bds_push_cash_switch = BDSPushCashSwitchToWebViews;

        // 拦截启动时间上报：默认开。开关开才装 hook；装后每次读开关，关了立即放行。
        if (cfgBool(@"blockLaunchTimeUpload", YES)) {
            BDSInstallLaunchTimeBlocking();
        }

        // 1.8.1 起，enabled 只代表“基础功能总开关”。
        // 高级功能仍按各自开关独立加载，不能因基础功能关闭而提前返回。
        BOOL basicEnabled = cfgBool(@"enabled", NO);

        // 只在至少一个 C 层高级功能开启时安装 fishhook GOT 替换。
        // fishhook 保存的 orig 指针直接指向 libSystem 真实地址，
        // 调用 orig 不经过 GOT，结构上不可能递归。
        BOOL hasCHookFeature = BDSHasEnabledCHookFeature();
        if (hasCHookFeature) installCHooks();

        // 同步 C 全局开关
        // g_enabledC 表示插件 C 层基础设施已加载，不映射基础总开关。
        bds_sync_c_switches();

        // 使用持久化偏移量和真实 boot time 生成稳定值：同一次系统启动期间，
        // App 重启不会重新跳到另一个随机日期；设备真实重启后会随之更新。
        if (g_bootOffsetSeconds <= 0) {
            NSInteger ov = cfgInt(@"bootTimeOffsetSeconds", 0);
            if (BDSBootOffsetSane(ov)) g_bootOffsetSeconds = (double)ov;
        }
        if (BDS_ATOMIC_GET(g_spoofBootTimeC) && g_fakeBootTime.tv_sec == 0) {
            NSInteger offsetSeconds = cfgInt(@"bootTimeOffsetSeconds", 0);
            if (!BDSBootOffsetSane(offsetSeconds)) {
                // 旧配置（1~8 天）或异常值：按新规则重抽一次并写回，
                // 避免每次启动都重抽导致开机时间跳动。
                offsetSeconds = BDSRandomBootOffsetSeconds();
                saveConfigValues(@{@"bootTimeOffsetSeconds": @(offsetSeconds)});
            }
            g_bootOffsetSeconds = (double)offsetSeconds;
            // 反推一个加到"清醒时长"上的偏移，使 systemUptime 那条路
            // 与 kern.boottime 那条路给出同一个运行时长。
            //
            // 关键：读真值前必须先把 systemUptime 的钩子摘掉。
            // 否则如果本函数被二次调用（loadConfig 有多处调用点），
            // 这里读到的会是"已经加过偏移"的假值，偏移就被加了两次
            // （实测症状：面板显示 205 天，正确值应为 166 天，多出 39 天 = 真机清醒时长）。
            g_uptimeAddOffset = 0;
            {
                // 真清醒时长直接用 mach_absolute_time 算，不碰被钩的 systemUptime。
                // 这样无论 loadConfig 被调用几次、钩子装没装上，读到的都是真值，
                // 从根上杜绝"偏移被加两次"（实测症状：面板 205 天，正确应为 166 天）。
                NSTimeInterval realAwake = bds_real_awake_uptime();
                g_realSystemUptime = realAwake;
                NSTimeInterval wantFake = bds_wall_uptime_now() + (double)offsetSeconds;
                g_uptimeAddOffset = wantFake - realAwake;
            }
            struct timeval realBootTime = {0, 0};
            size_t realBootTimeLength = sizeof(realBootTime);
            if (!orig_sysctlbyname ||
                orig_sysctlbyname("kern.boottime", &realBootTime, &realBootTimeLength, NULL, 0) != 0) {
                gettimeofday(&realBootTime, NULL);
            }
            g_fakeBootTime = realBootTime;
            g_fakeBootTime.tv_sec -= offsetSeconds;
        }

        // UIDevice：公开基础参数只在基础总开关开启时安装。
        // IDFV 与电池属于高级功能，分别跟随高级开关加载。
        Class cls = objc_getClass("UIDevice");
        if (basicEnabled) {
            hookInst(cls, @selector(systemVersion), (IMP)new_systemVersion, &orig_systemVersion);
            hookInst(cls, @selector(model), (IMP)new_model, &orig_model);
            hookInst(cls, @selector(localizedModel), (IMP)new_localizedModel, &orig_localizedModel);
            hookInst(cls, @selector(name), (IMP)new_name, &orig_name);
            hookInst(cls, @selector(systemName), (IMP)new_systemName, &orig_systemName);
        }
        if (cfgBool(@"spoofBaiduSDK", NO)) {
            hookInst(cls, @selector(identifierForVendor), (IMP)new_identifierForVendor, &orig_identifierForVendor);
        }

        if (cfgBool(@"spoofBattery", NO)) {
            hookInst(cls, @selector(batteryLevel), (IMP)new_batteryLevel, &orig_batteryLevel);
            hookInst(cls, @selector(batteryState), (IMP)new_batteryState, &orig_batteryState);
            hookInst(cls, @selector(batteryMonitoringEnabled), (IMP)new_batteryMonitoringEnabled, &orig_batteryMonitoringEnabled);
            bds_battery_start();
        }

        if (basicEnabled && cfgBool(@"spoofAdvertisingIdentifiers", NO)) {
            cls = objc_getClass("ASIdentifierManager");
            hookInst(cls, @selector(advertisingIdentifier), (IMP)new_advertisingIdentifier, &orig_advertisingIdentifier);
        }

        // NSProcessInfo 公开版本和基础硬件参数
        cls = objc_getClass("NSProcessInfo");
        if (basicEnabled) {
            hookInst(cls, @selector(operatingSystemVersion), (IMP)new_operatingSystemVersion, &orig_operatingSystemVersion);
            hookInst(cls, @selector(operatingSystemVersionString), (IMP)new_operatingSystemVersionString, &orig_operatingSystemVersionString);
        }
        if (basicEnabled && cfgBool(@"spoofProcessHardware", NO)) {
            hookInst(cls, @selector(hostName), (IMP)new_hostName, &orig_hostName);
            hookInst(cls, @selector(physicalMemory), (IMP)new_physicalMemory, &orig_physicalMemory);
hookInst(cls, @selector(systemUptime), (IMP)new_systemUptime, &orig_systemUptime);
        }

        if (basicEnabled && cfgBool(@"spoofLocale", NO)) {
            cls = objc_getClass("NSLocale");
            hookInst(cls, @selector(localeIdentifier), (IMP)new_localeIdentifier, &orig_localeIdentifier);

            // 时区跟随“语言与地区”一起开：地区伪装了而时区还是真机的，会自相矛盾。
            // 固定按内地（Asia/Shanghai），不做与伪装地区的联动（用户明确要求）。
            cls = objc_getClass("NSTimeZone");
            hookInst(cls, @selector(localTimeZone), (IMP)new_localTimeZone, &orig_localTimeZone);
            hookInst(cls, @selector(systemTimeZone), (IMP)new_systemTimeZone, &orig_systemTimeZone);
            hookInst(cls, @selector(defaultTimeZone), (IMP)new_defaultTimeZone, &orig_defaultTimeZone);
        }

        if (basicEnabled && cfgBool(@"spoofCarrier", NO)) {
            cls = objc_getClass("CTTelephonyNetworkInfo");
            hookInst(cls, @selector(subscriberCellularProvider), (IMP)new_subscriberCellularProvider, &orig_subscriberCellularProvider);
            hookInst(cls, @selector(serviceSubscriberCellularProviders), (IMP)new_serviceSubscriberCellularProviders, &orig_serviceSubscriberCellularProviders);
            hookInst(cls, @selector(currentRadioAccessTechnology), (IMP)new_currentRadioAccessTechnology, &orig_currentRadioAccessTechnology);
            hookInst(cls, @selector(serviceCurrentRadioAccessTechnology), (IMP)new_serviceCurrentRadioAccessTechnology, &orig_serviceCurrentRadioAccessTechnology);

            cls = objc_getClass("CTCarrier");
            hookInst(cls, @selector(carrierName), (IMP)new_carrierName, &orig_carrierName);
            hookInst(cls, @selector(mobileCountryCode), (IMP)new_mobileCountryCode, &orig_mobileCountryCode);
            hookInst(cls, @selector(mobileNetworkCode), (IMP)new_mobileNetworkCode, &orig_mobileNetworkCode);
            hookInst(cls, @selector(isoCountryCode), (IMP)new_isoCountryCode, &orig_isoCountryCode);
            hookInst(cls, @selector(allowsVOIP), (IMP)new_allowsVOIP, &orig_allowsVOIP);
        }

        if (basicEnabled && cfgBool(@"spoofScreen", NO)) {
            cls = objc_getClass("UIScreen");
            hookInst(cls, @selector(bounds), (IMP)new_bounds, &orig_bounds);
            hookInst(cls, @selector(nativeBounds), (IMP)new_nativeBounds, &orig_nativeBounds);
            hookInst(cls, @selector(scale), (IMP)new_scale, &orig_scale);
        }

        if (basicEnabled && cfgBool(@"spoofStorage", NO)) {
            cls = objc_getClass("NSFileManager");
            hookInst(cls, @selector(attributesOfFileSystemForPath:error:), (IMP)new_attributesOfFileSystemForPath, &orig_attributesOfFileSystemForPath);
        }

        // CUID 五件套容器隔离：独立开关「设备标识(CUID)隔离」（已从百度身份参数拆出）。
        // 新容器先物理清空共享 CUID 钥匙串（必须在 SDK 读 CUID 前），
        // 再 hook 真实输出类，让 SDK 自然重生并锁定容器值。
        if (cfgBool(@"cuidIsolation", NO)) {
            bds_cuidResetIfNeeded();
            installBaiduSDKHooks();
        }
        // 登录归档(di/DVIF) 仍跟随「百度身份参数」总开关，与 CUID 隔离解耦。
        if (basicEnabled && cfgBool(@"spoofBaiduSDK", NO)) {
            installPassportLoginArchiveHooks();
        }

        // 定向机型/iOS/屏幕不依赖基础总开关；内部 IDFV 出口随高级身份一起安装并共用同一个值。
        if (cfgBool(@"spoofBaiduTargeted", NO) || cfgBool(@"spoofBaiduSDK", NO) ||
            cfgBool(@"spoofBaiduTargetedScreen", NO) || cfgBool(@"spoofBaiduTargetedUA", NO)) {
            installBaiduTargetedHooks();
        }
        // 【并入自 12.10.02】定向屏幕开着时：先挂启动层屏幕改写，再晚 0.5 秒挂外层，
        // 让提现探针等后挂的记录器看到的是抽中机型像素，而不是真机 750_1334。
        if (cfgBool(@"spoofBaiduTargetedScreen", NO)) {
            bds_pass_install_session();
            Class wkScreen = objc_getClass("WKWebView");
            if (wkScreen) hookInst(wkScreen, @selector(loadRequest:), (IMP)bds_wk_loadRequest, &bds_o_wk_load);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                bds_install_screen_outer();
            });
        }

        // 登录页网页标识：只替换 CPU iPhone OS 的系统号，跟随 di 的 SystemVersion。
        if (cfgBool(@"spoofBaiduSDK", NO)) {
            cls = objc_getClass("WKWebView");
            if (cls) {
                hookInst(cls, @selector(setCustomUserAgent:), (IMP)new_wk_setCustomUserAgent, &orig_wk_setCustomUserAgent);
            }
        }

        // User-Agent hook
        if (cfgBool(@"spoofUserAgent", NO)) {
            cls = objc_getClass("WKWebView");
            if (cls) {
                hookInst(cls, @selector(customUserAgent), (IMP)new_wk_customUserAgent, &orig_wk_customUserAgent);
            }
            cls = objc_getClass("NSMutableURLRequest");
            if (cls) {
                hookInst(cls, @selector(setValue:forHTTPHeaderField:), (IMP)new_nsmurl_setValue, &orig_nsmurl_setValue);
                hookInst(cls, @selector(addValue:forHTTPHeaderField:), (IMP)new_nsmurl_addValue, &orig_nsmurl_addValue);
            }
        }

        // 越狱检测绕过（ObjC 层 + D: NSBundle 过滤）
        if (cfgBool(@"bypassJailbreakDetect", NO)) {
            cls = objc_getClass("NSFileManager");
            hookInst(cls, @selector(fileExistsAtPath:), (IMP)new_fileExistsAtPath, &orig_fileExistsAtPath);
            hookInst(cls, @selector(fileExistsAtPath:isDirectory:), (IMP)new_fileExistsAtPathIsDir, &orig_fileExistsAtPathIsDir);

            // D: NSBundle 遍历过滤
            cls = objc_getClass("NSBundle");
            hookClass(cls, @selector(allFrameworks), (IMP)new_allFrameworks, &orig_allFrameworks);
            hookClass(cls, @selector(allBundles), (IMP)new_allBundles, &orig_allBundles);
            Method m = class_getClassMethod(cls, @selector(loadedBundles));
            if (m) {
                hookClass(cls, @selector(loadedBundles), (IMP)new_loadedBundles, &orig_loadedBundles);
            }
        }

        // 名单里的 App，canOpenURL 按容器名单回答。不在名单里的仍走原来的判断。
        cls = objc_getClass("UIApplication");
        hookInst(cls, @selector(canOpenURL:), (IMP)new_canOpenURL, &orig_canOpenURL);
        bds_install_hook_ad();
        _dyld_register_func_for_add_image(bds_install_image_cb);
        bds_install_retry();

        // P3: App Group 共享容器隔离
        if (cfgBool(@"spoofAppGroup", NO)) {
            cls = objc_getClass("NSFileManager");
            hookInst(cls, @selector(containerURLForSecurityApplicationGroupIdentifier:),
                     (IMP)new_containerURL, &orig_containerURL);
        }

        // P4: 剪贴板保护
        if (cfgBool(@"spoofPasteboard", NO)) {
            cls = objc_getClass("UIPasteboard");
            hookInst(cls, @selector(string), (IMP)new_pb_string, &orig_pb_string);
            hookInst(cls, @selector(strings), (IMP)new_pb_strings, &orig_pb_strings);
            hookInst(cls, @selector(URL), (IMP)new_pb_URL, &orig_pb_URL);
            hookInst(cls, @selector(items), (IMP)new_pb_items, &orig_pb_items);
        }

        // P7: 定位保护
        if (cfgBool(@"spoofLocation", NO)) {
            cls = objc_getClass("CLLocationManager");
            if (cls) {
                hookClass(cls, @selector(locationServicesEnabled),
                          (IMP)new_clm_locationServicesEnabled_class,
                          &orig_clm_locationServicesEnabled_class);
                Method authMethod = class_getClassMethod(cls, @selector(authorizationStatus));
                if (authMethod) {
                    hookClass(cls, @selector(authorizationStatus),
                              (IMP)new_clm_authorizationStatus_class,
                              &orig_clm_authorizationStatus_class);
                }
                hookInst(cls, @selector(authorizationStatus),
                         (IMP)new_clm_authorizationStatus_instance,
                         &orig_clm_authorizationStatus_instance);
                hookInst(cls, @selector(location), (IMP)new_clm_location, &orig_clm_location);
            }
        }

        // Q3: iCloud 容器隔离
        if (cfgBool(@"spoofUbiquity", NO)) {
            cls = objc_getClass("NSFileManager");
            hookInst(cls, @selector(URLForUbiquityContainerIdentifier:),
                     (IMP)new_ubiquityContainerURL, &orig_ubiquityContainerURL);
        }

        // Q4: 通讯录/日历权限返回拒绝；相机和照片均不 Hook。
        if (cfgBool(@"spoofPrivacyPermissions", NO)) {
            cls = objc_getClass("CNContactStore");
            if (cls) {
                hookClass(cls, @selector(authorizationStatusForEntityType:),
                          (IMP)new_cn_authorizationStatus, &orig_cn_authorizationStatus);
                hookInst(cls, @selector(requestAccessForEntityType:completionHandler:),
                         (IMP)new_cn_requestAccess, &orig_cn_requestAccess);
            }
            cls = objc_getClass("EKEventStore");
            if (cls) {
                hookClass(cls, @selector(authorizationStatusForEntityType:),
                          (IMP)new_ek_authorizationStatus, &orig_ek_authorizationStatus);
                hookInst(cls, @selector(requestAccessForEntityType:completionHandler:),
                         (IMP)new_ek_requestAccess, &orig_ek_requestAccess);
            }
        }

        // Q5: WebKit Cookie 过滤
        if (cfgBool(@"spoofWebKitCookie", NO)) {
            cls = objc_getClass("WKHTTPCookieStore");
            if (cls) {
                hookInst(cls, @selector(getAllCookies:),
                         (IMP)new_wk_getAllCookies, &orig_wk_getAllCookies);
            }
            cls = objc_getClass("NSHTTPCookie");
            if (cls) {
                Method m1 = class_getClassMethod(cls, @selector(requestHeaderFieldsWithCookies:));
                if (m1) {
                    hookClass(cls, @selector(requestHeaderFieldsWithCookies:),
                              (IMP)new_cookieRequestHeaders, &orig_cookieRequestHeaders);
                }
                Method m2 = class_getClassMethod(cls, @selector(cookiesWithResponseHeaderFields:forURL:));
                if (m2) {
                    hookClass(cls, @selector(cookiesWithResponseHeaderFields:forURL:),
                              (IMP)new_cookieSetCookies, &orig_cookieSetCookies);
                }
            }
        }
    }
}
