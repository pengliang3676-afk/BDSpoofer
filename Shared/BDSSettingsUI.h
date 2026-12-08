#import <UIKit/UIKit.h>
#import <math.h>
#import "BDSConfigPolicy.h"

// ============================================================================
//  BDSSettingsUI.h —— 共享六级 UI 界面（管理器 X 与注入插件 M 共用）
//  --------------------------------------------------------------------------
//  目录：
//    一、公共配色与六级徽章样式
//    二、插件主面板（BDSActionPage：顶部状态卡 + 总一键 + 六级入口）
//    三、六级详情开关页（BDSTierDetailPage：管理器与插件共用）
//    四、六级总览折叠页（BDSAssociationPage）
//    五、王级定向选择页（BDSTargetedPage）
//    六、神级 CUID 子项页（BDSCuidPage）
//    七、六级可视化诊断自检页（BDSSelfTestPage，仅插件 M）
//    八、辅助工具：自动上滑参数页（BDSSwipeParamsPage，仅插件 M）
// ============================================================================

#pragma mark - 一、公共配色与六级徽章样式

static UIColor *BDSRandomButtonColor(NSUInteger index) {
    return @[[UIColor colorWithRed:0.82 green:0.17 blue:0.23 alpha:1],
             [UIColor colorWithRed:0.10 green:0.50 blue:0.28 alpha:1],
             [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1]][MIN(index,2)];
}

static UIColor *BDSOrangeTotalColor(void) {
    return [UIColor colorWithRed:0.92 green:0.42 blue:0.02 alpha:1];
}

static UIColor *BDSTierBadgeColor(NSString *tierID) {
    if ([tierID isEqualToString:@"basic"])     return [UIColor colorWithRed:0.06 green:0.45 blue:0.92 alpha:1];
    if ([tierID isEqualToString:@"medium"])    return [UIColor colorWithRed:0.05 green:0.58 blue:0.53 alpha:1];
    if ([tierID isEqualToString:@"advanced"])  return [UIColor colorWithRed:0.31 green:0.27 blue:0.86 alpha:1];
    if ([tierID isEqualToString:@"king"])      return [UIColor colorWithRed:0.55 green:0.24 blue:0.86 alpha:1];
    if ([tierID isEqualToString:@"god"])       return [UIColor colorWithRed:0.85 green:0.47 blue:0.02 alpha:1];
    if ([tierID isEqualToString:@"forbidden"]) return [UIColor colorWithRed:0.84 green:0.15 blue:0.18 alpha:1];
    return UIColor.systemBlueColor;
}

static UITableViewCell *BDSBuildTierEntryCell(NSDictionary *tier, NSDictionary *config) {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    BOOL risk = [tier[@"risk"] boolValue];
    UIColor *accent = BDSTierBadgeColor(tier[@"id"]);
    if (risk) {
        cell.backgroundColor = [accent colorWithAlphaComponent:0.06];
    }

    UILabel *badge = [[UILabel alloc] init];
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.text = tier[@"num"];
    badge.font = [UIFont boldSystemFontOfSize:13];
    badge.textColor = UIColor.whiteColor;
    badge.textAlignment = NSTextAlignmentCenter;
    badge.backgroundColor = accent;
    badge.layer.cornerRadius = 7;
    badge.layer.masksToBounds = YES;

    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = risk ? [NSString stringWithFormat:@"%@（慎开）", tier[@"name"]] : tier[@"name"];
    title.font = [UIFont boldSystemFontOfSize:16];
    title.textColor = risk ? accent : UIColor.labelColor;

    UILabel *sub = [[UILabel alloc] init];
    sub.translatesAutoresizingMaskIntoConstraints = NO;
    sub.text = tier[@"subtitle"];
    sub.font = [UIFont systemFontOfSize:12];
    sub.textColor = UIColor.secondaryLabelColor;
    sub.numberOfLines = 1;
    sub.lineBreakMode = NSLineBreakByTruncatingTail;

    NSUInteger onCount = BDSTierEnabledCount(config, tier);
    UILabel *pill = [[UILabel alloc] init];
    pill.translatesAutoresizingMaskIntoConstraints = NO;
    pill.text = [NSString stringWithFormat:@" %@ ", BDSTierBadgeText(config, tier)];
    pill.font = [UIFont boldSystemFontOfSize:12];
    pill.textAlignment = NSTextAlignmentCenter;
    pill.layer.cornerRadius = 9;
    pill.layer.masksToBounds = YES;
    if (risk) {
        pill.backgroundColor = onCount > 0 ? accent : UIColor.tertiarySystemFillColor;
        pill.textColor = onCount > 0 ? UIColor.whiteColor : UIColor.secondaryLabelColor;
    } else {
        pill.backgroundColor = [accent colorWithAlphaComponent:0.14];
        pill.textColor = accent;
    }
    [pill setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [pill setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    [cell.contentView addSubview:badge];
    [cell.contentView addSubview:title];
    [cell.contentView addSubview:sub];
    [cell.contentView addSubview:pill];

    [NSLayoutConstraint activateConstraints:@[
        [badge.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:14],
        [badge.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [badge.widthAnchor constraintEqualToConstant:28],
        [badge.heightAnchor constraintEqualToConstant:28],

        [pill.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-6],
        [pill.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [pill.heightAnchor constraintEqualToConstant:22],

        [title.leadingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:11],
        [title.trailingAnchor constraintLessThanOrEqualToAnchor:pill.leadingAnchor constant:-8],
        [title.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:10],

        [sub.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [sub.trailingAnchor constraintLessThanOrEqualToAnchor:pill.leadingAnchor constant:-8],
        [sub.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:2],
        [sub.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-10],
    ]];
    return cell;
}

#pragma mark - 二、插件主面板（BDSActionPage：顶部状态卡 + 总一键 + 六级入口）

@interface BDSActionPage : UITableViewController
@property(nonatomic,copy) NSString *summaryLead;
@property(nonatomic,copy) NSString *summaryRest;
@property(nonatomic,copy) NSString *tierSummary;
@property(nonatomic,copy) NSString *udidText;
@property(nonatomic,assign) BOOL swipeOn;
@property(nonatomic,copy) NSDictionary *(^configurationProvider)(void);
@property(nonatomic,copy) void (^refreshHeaderData)(void);
@property(nonatomic,copy) void (^runAllRandom)(void);
@property(nonatomic,copy) void (^openTier)(NSDictionary *tier);
@property(nonatomic,copy) void (^openSelfTest)(void);
@property(nonatomic,copy) void (^restoreSafe)(void);
@property(nonatomic,copy) void (^captureScreen)(void);
@property(nonatomic,copy) void (^toggleSwipe)(void);
@property(nonatomic,copy) void (^openSwipeParams)(void);
- (void)rebuildTableHeader;
@end

@implementation BDSActionPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 58;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(close)];
    [self rebuildTableHeader];
    [self rebuildTableFooter];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.refreshHeaderData) self.refreshHeaderData();
    [self rebuildTableHeader];
    [self rebuildTableFooter];
    [self.tableView reloadData];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateHeaderFooterWidths];
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (CGFloat)bdsTextHeight:(NSString *)text width:(CGFloat)width font:(UIFont *)font {
    CGRect bounds = [text ?: @"" boundingRectWithSize:CGSizeMake(MAX(80, width), CGFLOAT_MAX)
                                              options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                           attributes:@{NSFontAttributeName: font}
                                              context:nil];
    return ceil(bounds.size.height);
}

- (void)updateHeaderFooterWidths {
    CGFloat w = CGRectGetWidth(self.tableView.bounds);
    if (w <= 0) return;
    if (self.tableView.tableHeaderView && fabs(CGRectGetWidth(self.tableView.tableHeaderView.frame) - w) > 0.5) {
        [self rebuildTableHeader];
    }
    if (self.tableView.tableFooterView && fabs(CGRectGetWidth(self.tableView.tableFooterView.frame) - w) > 0.5) {
        [self rebuildTableFooter];
    }
}

- (void)rebuildTableHeader {
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    if (width < 200) width = 360;
    CGFloat cardInset = 16.0;
    CGFloat cardWidth = MAX(200, width - cardInset * 2.0);
    CGFloat btnW = 54.0, btnGap = 6.0, rightAreaW = btnW * 2.0 + btnGap;
    CGFloat textWidth = MAX(100, cardWidth - 32.0 - rightAreaW - 10.0);

    UIFont *leadFont = [UIFont boldSystemFontOfSize:15];
    UIFont *restFont = [UIFont systemFontOfSize:13];
    UIFont *tierFont = [UIFont systemFontOfSize:12];

    CGFloat leadH = [self bdsTextHeight:self.summaryLead width:textWidth font:leadFont];
    CGFloat restH = [self bdsTextHeight:self.summaryRest width:textWidth font:restFont];
    CGFloat topBlockH = MAX(leadH + 4 + restH, 74.0);
    CGFloat tierH = [self bdsTextHeight:self.tierSummary width:cardWidth - 28.0 font:tierFont];
    CGFloat cardH = 14 + topBlockH + 10 + 1 + 8 + tierH + 12;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, cardH + 12)];
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(cardInset, 8, cardWidth, cardH)];
    card.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    card.layer.cornerRadius = 14;
    card.layer.masksToBounds = YES;

    UILabel *lead = [[UILabel alloc] initWithFrame:CGRectMake(14, 14, textWidth, leadH)];
    lead.numberOfLines = 0;
    lead.font = leadFont;
    lead.textColor = UIColor.labelColor;
    lead.text = self.summaryLead;
    [card addSubview:lead];

    UILabel *rest = [[UILabel alloc] initWithFrame:CGRectMake(14, 14 + leadH + 4, textWidth, restH)];
    rest.numberOfLines = 0;
    rest.font = restFont;
    rest.textColor = UIColor.secondaryLabelColor;
    rest.text = self.summaryRest;
    [card addSubview:rest];

    // 右上角按钮：左「参数」、右「上滑」，下方「截屏」（按用户指定顺序）
    CGFloat rightX = cardWidth - 14 - rightAreaW;
    UIButton *params = [UIButton buttonWithType:UIButtonTypeSystem];
    params.frame = CGRectMake(rightX, 12, btnW, 34);
    params.backgroundColor = [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1];
    params.layer.cornerRadius = 8;
    params.layer.masksToBounds = YES;
    params.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    [params setTitle:@"参数" forState:UIControlStateNormal];
    [params setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [params addTarget:self action:@selector(paramsTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:params];

    UIButton *swipe = [UIButton buttonWithType:UIButtonTypeSystem];
    swipe.frame = CGRectMake(rightX + btnW + btnGap, 12, btnW, 34);
    swipe.backgroundColor = self.swipeOn ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1]
                                         : [UIColor colorWithWhite:0.58 alpha:1];
    swipe.layer.cornerRadius = 8;
    swipe.layer.masksToBounds = YES;
    swipe.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    [swipe setTitle:@"上滑" forState:UIControlStateNormal];
    [swipe setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [swipe addTarget:self action:@selector(swipeTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:swipe];

    if (self.captureScreen) {
        UIButton *shot = [UIButton buttonWithType:UIButtonTypeSystem];
        shot.frame = CGRectMake(rightX, 12 + 34 + 6, rightAreaW, 32);
        shot.backgroundColor = [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1];
        shot.layer.cornerRadius = 8;
        shot.layer.masksToBounds = YES;
        shot.titleLabel.font = [UIFont boldSystemFontOfSize:14];
        [shot setTitle:@"截屏" forState:UIControlStateNormal];
        [shot setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        [shot addTarget:self action:@selector(captureScreenTapped) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:shot];
    }

    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(14, 14 + topBlockH + 10, cardWidth - 28, 0.5)];
    divider.backgroundColor = UIColor.separatorColor;
    [card addSubview:divider];

    UILabel *tiers = [[UILabel alloc] initWithFrame:CGRectMake(14, 14 + topBlockH + 19, cardWidth - 28, tierH)];
    tiers.numberOfLines = 0;
    tiers.font = tierFont;
    tiers.textColor = UIColor.secondaryLabelColor;
    tiers.text = self.tierSummary ?: @"";
    [card addSubview:tiers];

    [header addSubview:card];
    self.tableView.tableHeaderView = header;
}

- (void)rebuildTableFooter {
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    if (width < 200) width = 360;
    CGFloat inset = 16.0;
    CGFloat fullW = MAX(200, width - inset * 2.0);
    CGFloat halfGap = 10.0;
    CGFloat halfW = (fullW - halfGap) / 2.0;

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 138)];

    UIButton *selfTest = [UIButton buttonWithType:UIButtonTypeSystem];
    selfTest.frame = CGRectMake(inset, 4, halfW, 46);
    selfTest.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    selfTest.layer.cornerRadius = 12;
    selfTest.layer.masksToBounds = YES;
    selfTest.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [selfTest setTitle:@"诊断自检  ›" forState:UIControlStateNormal];
    [selfTest setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [selfTest addTarget:self action:@selector(selfTestTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:selfTest];

    UIButton *safe = [UIButton buttonWithType:UIButtonTypeSystem];
    safe.frame = CGRectMake(inset + halfW + halfGap, 4, halfW, 46);
    safe.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    safe.layer.cornerRadius = 12;
    safe.layer.masksToBounds = YES;
    safe.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [safe setTitle:@"恢复安全" forState:UIControlStateNormal];
    [safe setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [safe addTarget:self action:@selector(restoreSafeTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:safe];

    UILabel *udid = [[UILabel alloc] initWithFrame:CGRectMake(inset, 58, fullW, 18)];
    udid.text = self.udidText ?: @"";
    udid.font = [UIFont systemFontOfSize:11];
    udid.textAlignment = NSTextAlignmentCenter;
    udid.textColor = UIColor.secondaryLabelColor;
    udid.adjustsFontSizeToFitWidth = YES;
    udid.minimumScaleFactor = 0.45;
    [footer addSubview:udid];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(inset, 82, fullW, 44);
    closeBtn.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    closeBtn.layer.cornerRadius = 12;
    closeBtn.layer.masksToBounds = YES;
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [closeBtn setTitle:@"关闭" forState:UIControlStateNormal];
    [closeBtn setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:closeBtn];

    self.tableView.tableFooterView = footer;
}

- (void)swipeTapped { if (self.toggleSwipe) self.toggleSwipe(); [self rebuildTableHeader]; }
- (void)paramsTapped { if (self.openSwipeParams) self.openSwipeParams(); }
- (void)captureScreenTapped { if (self.captureScreen) self.captureScreen(); }
- (void)selfTestTapped { if (self.openSelfTest) self.openSelfTest(); }
- (void)restoreSafeTapped { if (self.restoreSafe) self.restoreSafe(); }
- (void)allRandomTapped { if (self.runAllRandom) self.runAllRandom(); }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 1 : (NSInteger)BDSTierDefinitions().count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 1 ? @"六级功能分区（点选进入开关与参数）" : nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.backgroundColor = BDSOrangeTotalColor();
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        UILabel *label = [[UILabel alloc] init];
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.text = @"总一键随机";
        label.font = [UIFont boldSystemFontOfSize:17];
        label.textColor = UIColor.whiteColor;
        label.textAlignment = NSTextAlignmentCenter;
        [cell.contentView addSubview:label];
        [NSLayoutConstraint activateConstraints:@[
            [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:12],
            [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12],
            [label.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:13],
            [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-13],
        ]];
        return cell;
    }
    NSDictionary *config = self.configurationProvider ? (self.configurationProvider() ?: @{}) : @{};
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)indexPath.row];
    return BDSBuildTierEntryCell(tier, config);
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        [self allRandomTapped];
        return;
    }
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)indexPath.row];
    if (self.openTier) self.openTier(tier);
}
@end

#pragma mark - 三、六级详情开关页（BDSTierDetailPage：管理器与插件共用）

@interface BDSTierDetailPage : UITableViewController
@property(nonatomic,copy) NSDictionary *tier;
@property(nonatomic,copy) NSDictionary *configuration;
@property(nonatomic,copy) NSDictionary *(^configurationProvider)(void);
@property(nonatomic,copy) BOOL (^saveChanges)(NSDictionary *changes);
@property(nonatomic,copy) NSArray<NSDictionary *> *extraActions;
@end

@implementation BDSTierDetailPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [NSString stringWithFormat:@"%@、%@", self.tier[@"num"] ?: @"", self.tier[@"name"] ?: @""];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 58;
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.configurationProvider) {
        self.configuration = self.configurationProvider() ?: @{};
    }
    [self.tableView reloadData];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.extraActions.count ? 2 : 1;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return (NSInteger)[self.tier[@"items"] count];
    return (NSInteger)self.extraActions.count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return self.tier[@"subtitle"];
    return @"本级专属操作";
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section != 0) return nil;
    if ([self.tier[@"risk"] boolValue]) {
        return @"⚠ 禁区项均为高风险强侵入钩子，默认彻底关闭，总一键不会修改。无排查需求请保持全关。";
    }
    if ([self.tier[@"id"] isEqualToString:@"king"]) {
        return @"定向屏幕与网页系统号由总一键默认打开；定向其余 4 项默认关、不锁死，可点下方手动开关。";
    }
    if ([self.tier[@"id"] isEqualToString:@"god"]) {
        return @"管理器总一键会自动开启 CUID 隔离与 5 子项并删锁；插件总一键不碰 CUID。改完请彻底重启百度。";
    }
    return @"开关修改后即时写入配置；部分系统级钩子建议彻底关闭百度再打开。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        NSDictionary *act = self.extraActions[(NSUInteger)indexPath.row];
        cell.textLabel.text = act[@"title"];
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
        cell.textLabel.textColor = act[@"color"] ?: UIColor.systemBlueColor;
        cell.detailTextLabel.text = act[@"subtitle"];
        cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
        cell.detailTextLabel.numberOfLines = 0;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSArray *items = self.tier[@"items"];
    NSDictionary *item = items[(NSUInteger)indexPath.row];
    NSString *key = item[@"key"];
    cell.textLabel.text = item[@"name"];
    cell.textLabel.numberOfLines = 0;
    cell.detailTextLabel.text = item[@"note"] ?: ([item[@"off"] boolValue] ? @"默认关闭" : nil);
    cell.detailTextLabel.textColor = [self.tier[@"risk"] boolValue] ? BDSTierBadgeColor(@"forbidden") : UIColor.secondaryLabelColor;
    cell.detailTextLabel.numberOfLines = 0;

    id stored = self.configuration[key];
    BOOL on = stored ? [stored boolValue]
                     : ([key isEqualToString:@"blockLaunchTimeUpload"] ||
                        [key isEqualToString:@"spoofProxyDetection"]);
    UISwitch *toggle = [[UISwitch alloc] init];
    toggle.on = on;
    toggle.tag = indexPath.row;
    toggle.accessibilityLabel = item[@"name"];
    [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSwitch:(UISwitch *)sender {
    NSArray *items = self.tier[@"items"];
    if (sender.tag < 0 || (NSUInteger)sender.tag >= items.count) return;
    NSString *key = items[(NSUInteger)sender.tag][@"key"];
    NSDictionary *changes = @{key: @(sender.on)};
    if (self.saveChanges && self.saveChanges(changes)) {
        NSMutableDictionary *updated = [self.configuration mutableCopy] ?: [NSMutableDictionary dictionary];
        [updated addEntriesFromDictionary:changes];
        self.configuration = updated;
    } else {
        sender.on = !sender.on;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"保存失败"
                                                                       message:@"设置没有完整写入，请返回后刷新再试。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section != 1) return;
    void (^action)(void) = self.extraActions[(NSUInteger)indexPath.row][@"action"];
    if (action) action();
}
@end

#pragma mark - 四、六级总览折叠页（BDSAssociationPage，兼容备用入口）

@interface BDSAssociationPage : UITableViewController
@property(nonatomic,copy) NSDictionary *configuration;
@property(nonatomic,copy) BOOL (^saveChanges)(NSDictionary *);
@property(nonatomic,copy) void (^editParameters)(NSUInteger);
@property(nonatomic,strong) NSMutableIndexSet *expanded;
@end

@implementation BDSAssociationPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"六级反关联设置";
    self.expanded = [NSMutableIndexSet indexSetWithIndex:0];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return (NSInteger)BDSTierDefinitions().count; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (![self.expanded containsIndex:(NSUInteger)section]) return 0;
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)section];
    return (NSInteger)[tier[@"items"] count];
}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 50; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)section];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = section;
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    UIButtonConfiguration *style = [UIButtonConfiguration plainButtonConfiguration];
    style.contentInsets = NSDirectionalEdgeInsetsMake(0, 16, 0, 16);
    button.configuration = style;
    button.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    BOOL open = [self.expanded containsIndex:(NSUInteger)section];
    NSString *title = [NSString stringWithFormat:@"%@  %@、%@（%@）",
                       open ? @"▾" : @"▸", tier[@"num"], tier[@"name"],
                       BDSTierBadgeText(self.configuration, tier)];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[tier[@"risk"] boolValue] ? BDSTierBadgeColor(@"forbidden") : UIColor.labelColor
                 forState:UIControlStateNormal];
    [button addTarget:self action:@selector(toggleGroup:) forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)toggleGroup:(UIButton *)sender {
    if ([self.expanded containsIndex:(NSUInteger)sender.tag]) [self.expanded removeIndex:(NSUInteger)sender.tag];
    else [self.expanded addIndex:(NSUInteger)sender.tag];
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:(NSUInteger)sender.tag]
                  withRowAnimation:UITableViewRowAnimationAutomatic];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)indexPath.section];
    NSDictionary *item = tier[@"items"][(NSUInteger)indexPath.row];
    cell.textLabel.text = item[@"name"];
    cell.textLabel.numberOfLines = 0;
    cell.detailTextLabel.text = item[@"note"] ?: ([item[@"off"] boolValue] ? @"默认关闭" : nil);
    cell.detailTextLabel.numberOfLines = 0;
    UISwitch *toggle = [[UISwitch alloc] init];
    toggle.on = [self.configuration[item[@"key"]] boolValue];
    toggle.tag = indexPath.section * 100 + indexPath.row;
    toggle.accessibilityLabel = item[@"name"];
    [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSwitch:(UISwitch *)sender {
    NSDictionary *tier = BDSTierDefinitions()[(NSUInteger)(sender.tag / 100)];
    NSString *key = tier[@"items"][(NSUInteger)(sender.tag % 100)][@"key"];
    NSDictionary *changes = @{key: @(sender.on)};
    if (self.saveChanges && self.saveChanges(changes)) {
        NSMutableDictionary *updated = [self.configuration mutableCopy] ?: [NSMutableDictionary dictionary];
        [updated addEntriesFromDictionary:changes];
        self.configuration = updated;
    } else {
        sender.on = !sender.on;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"保存失败"
                                                                       message:@"设置没有完整写入，请返回后刷新再试。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
@end

#pragma mark - 五、王级定向选择页（BDSTargetedPage）

@interface BDSTargetedPage : UITableViewController
@property(nonatomic,strong) NSMutableSet<NSString *> *selection;
@property(nonatomic,copy) BOOL (^selectionChanged)(NSSet<NSString *> *);
@property(nonatomic,copy) void (^randomize)(void);
@end

@implementation BDSTargetedPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"四、王级 · 定向指纹";
    self.tableView.rowHeight = 56;
    if (!self.selection) self.selection = [NSMutableSet set];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.frame = CGRectMake(0, 0, 320, 52);
    button.backgroundColor = BDSTierBadgeColor(@"king");
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [button setTitle:@"一键随机已选定向指纹" forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [button addTarget:self action:@selector(runRandom) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView = button;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @"总一键默认只开屏幕与 User-Agent；其余项默认关、不锁死，需要时手动开启。";
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 5; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text = @[@"系统版本参数", @"机型标识参数", @"屏幕参数", @"User-Agent 参数", @"Push 参数"][(NSUInteger)indexPath.row];
    UISwitch *toggle = [[UISwitch alloc] init];
    toggle.tag = indexPath.row;
    toggle.on = [self.selection containsObject:BDSSelectedTargetKeys()[(NSUInteger)indexPath.row]];
    [toggle addTarget:self action:@selector(changeSelection:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSelection:(UISwitch *)sender {
    NSString *key = BDSSelectedTargetKeys()[(NSUInteger)sender.tag];
    NSMutableSet *next = [self.selection mutableCopy];
    if (sender.on) [next addObject:key]; else [next removeObject:key];
    if (!self.selectionChanged || self.selectionChanged(next)) self.selection = next;
    else sender.on = !sender.on;
}
- (void)runRandom {
    if (!self.selection.count) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"尚未选择项目"
                                                                       message:@"请先开启至少一项。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    if (self.randomize) self.randomize();
}
@end

#pragma mark - 六、神级 CUID 子项页（BDSCuidPage）

@interface BDSCuidPage : UITableViewController
@property(nonatomic,copy) NSDictionary *configuration;
@property(nonatomic,copy) BOOL (^saveChanges)(NSDictionary *);
@end

@implementation BDSCuidPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"五、神级 · 设备标识(CUID)";
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 1 : (NSInteger)BDSCuidSlotKeys().count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"总开关" : @"五项子开关（管理器总一键全开，可单独调整）";
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"默认关；管理器总一键会自动打开并删锁。已经用过的容器手动开不会自动重置旧锁。改完彻底重启百度。";
    return @"主 CUID 与 IID 物理上共用一套钥匙串，建议一起开/关；统计 CUID、PPA、UTDID 可独立选择。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    UISwitch *toggle = [[UISwitch alloc] init];
    cell.detailTextLabel.numberOfLines = 0;
    if (indexPath.section == 0) {
        cell.textLabel.text = @"设备标识(CUID)隔离";
        cell.detailTextLabel.text = @"总开关。勾选的子项按容器独立隔离";
        toggle.on = [self.configuration[@"cuidIsolation"] boolValue];
        toggle.tag = 0;
    } else {
        NSArray *names = @[@"主 CUID", @"安装标识 IID", @"统计 CUID (MTJ)", @"PPA CUID", @"UTDID"];
        NSArray *notes = @[@"主设备标识，51 位",
                           @"安装标识，与主 CUID 物理绑定",
                           @"统计 SDK 用，存跨容器剪贴板",
                           @"运行时设备指纹，容器相关",
                           @"阿里 OpenUDID，36 位"];
        NSString *slot = BDSCuidSlotKeys()[(NSUInteger)indexPath.row];
        cell.textLabel.text = names[(NSUInteger)indexPath.row];
        cell.detailTextLabel.text = notes[(NSUInteger)indexPath.row];
        toggle.on = BDSCuidChildEnabled(self.configuration, slot);
        toggle.tag = 100 + indexPath.row;
    }
    [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSwitch:(UISwitch *)sender {
    NSString *key = (sender.tag == 0)
        ? @"cuidIsolation"
        : BDSCuidChildKeyForSlot(BDSCuidSlotKeys()[(NSUInteger)(sender.tag - 100)]);
    NSDictionary *changes = @{key: @(sender.on)};
    if (self.saveChanges && self.saveChanges(changes)) {
        NSMutableDictionary *updated = [self.configuration mutableCopy] ?: [NSMutableDictionary dictionary];
        [updated addEntriesFromDictionary:changes];
        self.configuration = updated;
    } else {
        sender.on = !sender.on;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"保存失败"
                                                                       message:@"设置没有完整写入，请返回后刷新再试。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
@end

#if !BDS_MANAGER_BUILD

#pragma mark - 七、六级可视化诊断自检页（BDSSelfTestPage，仅插件 M）

// report 字典结构：
//   verdictTitle (NSString), verdictSubtitle (NSString), verdictWarn (NSNumber BOOL),
//   plainText (NSString, 用于复制/导出 TXT),
//   sections (NSArray<NSDictionary *>):
//     @{@"id", @"title", @"badge", @"risk", @"rows": @[@{@"name", @"detail", @"right", @"state": @"ok"/@"off"/@"warn", @"hasHit": @YES/@NO}]}
@interface BDSSelfTestPage : UITableViewController
@property(nonatomic,copy) NSDictionary *(^reportProvider)(void);
@property(nonatomic,copy) void (^copyReport)(NSString *text);
@property(nonatomic,copy) void (^shareReport)(NSString *text);
@property(nonatomic,copy) void (^resetCounters)(void);
@property(nonatomic,copy) void (^openLegacyCuidProbe)(void);
@property(nonatomic,strong) NSDictionary *report;
@property(nonatomic,strong) NSArray<NSDictionary *> *filteredSections;
@property(nonatomic,assign) NSInteger filterMode; // 0=全部六级, 1=有命中项, 2=仅看异常
@end

@implementation BDSSelfTestPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"六级诊断自检";
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 62;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"复制"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(copyTapped)];
    [self reloadReport];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.tableView.bounds);
    if (w > 200 && self.tableView.tableHeaderView &&
        fabs(CGRectGetWidth(self.tableView.tableHeaderView.frame) - w) > 0.5) {
        [self rebuildHeader];
        [self rebuildFooter];
    }
}
- (void)reloadReport {
    self.report = self.reportProvider ? (self.reportProvider() ?: @{}) : @{};
    [self applyFilter];
    [self rebuildHeader];
    [self rebuildFooter];
    [self.tableView reloadData];
}
- (void)applyFilter {
    NSArray<NSDictionary *> *all = self.report[@"sections"] ?: @[];
    if (self.filterMode == 0) {
        self.filteredSections = all;
        return;
    }
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *sec in all) {
        NSMutableArray *rows = [NSMutableArray array];
        for (NSDictionary *row in sec[@"rows"]) {
            if (self.filterMode == 1 && [row[@"hasHit"] boolValue]) [rows addObject:row];
            else if (self.filterMode == 2 && [row[@"state"] isEqualToString:@"warn"]) [rows addObject:row];
        }
        if (rows.count) {
            NSMutableDictionary *copy = [sec mutableCopy];
            copy[@"rows"] = rows;
            [out addObject:copy];
        }
    }
    self.filteredSections = out;
}
- (void)rebuildHeader {
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    if (width < 200) width = 360;
    CGFloat inset = 16.0;
    CGFloat cardW = MAX(200, width - inset * 2.0);
    BOOL warn = [self.report[@"verdictWarn"] boolValue];
    UIColor *bannerColor = warn ? BDSTierBadgeColor(@"forbidden") : [UIColor colorWithRed:0.08 green:0.58 blue:0.32 alpha:1];

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 128)];
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(inset, 8, cardW, 72)];
    card.backgroundColor = [bannerColor colorWithAlphaComponent:0.12];
    card.layer.cornerRadius = 14;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [bannerColor colorWithAlphaComponent:0.35].CGColor;

    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(14, 12, cardW - 28, 22)];
    t.text = self.report[@"verdictTitle"] ?: @"诊断自检";
    t.font = [UIFont boldSystemFontOfSize:15];
    t.textColor = bannerColor;
    t.adjustsFontSizeToFitWidth = YES;
    t.minimumScaleFactor = 0.75;
    [card addSubview:t];

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(14, 36, cardW - 28, 26)];
    sub.text = self.report[@"verdictSubtitle"] ?: @"";
    sub.font = [UIFont systemFontOfSize:12];
    sub.textColor = UIColor.secondaryLabelColor;
    sub.numberOfLines = 2;
    [card addSubview:sub];
    [header addSubview:card];

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"全部六级", @"有命中项", @"仅看异常"]];
    seg.frame = CGRectMake(inset, 88, cardW, 32);
    seg.selectedSegmentIndex = self.filterMode;
    [seg addTarget:self action:@selector(filterChanged:) forControlEvents:UIControlEventValueChanged];
    [header addSubview:seg];

    self.tableView.tableHeaderView = header;
}
- (void)rebuildFooter {
    CGFloat width = CGRectGetWidth(self.tableView.bounds);
    if (width < 200) width = 360;
    CGFloat inset = 16.0;
    CGFloat fullW = MAX(200, width - inset * 2.0);
    CGFloat halfGap = 10.0;
    CGFloat halfW = (fullW - halfGap) / 2.0;

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 114)];

    UIButton *share = [UIButton buttonWithType:UIButtonTypeSystem];
    share.frame = CGRectMake(inset, 6, halfW, 44);
    share.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    share.layer.cornerRadius = 12;
    share.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [share setTitle:@"分享 TXT" forState:UIControlStateNormal];
    [share setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [share addTarget:self action:@selector(shareTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:share];

    UIButton *reset = [UIButton buttonWithType:UIButtonTypeSystem];
    reset.frame = CGRectMake(inset + halfW + halfGap, 6, halfW, 44);
    reset.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    reset.layer.cornerRadius = 12;
    reset.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [reset setTitle:@"清零重测" forState:UIControlStateNormal];
    [reset setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [reset addTarget:self action:@selector(resetTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:reset];

    if (self.openLegacyCuidProbe) {
        UIButton *rawCuid = [UIButton buttonWithType:UIButtonTypeSystem];
        rawCuid.frame = CGRectMake(inset, 58, fullW, 42);
        rawCuid.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        rawCuid.layer.cornerRadius = 12;
        rawCuid.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        [rawCuid setTitle:@"神级专项：设备标识完整明文实测  ›" forState:UIControlStateNormal];
        [rawCuid setTitleColor:BDSTierBadgeColor(@"god") forState:UIControlStateNormal];
        [rawCuid addTarget:self action:@selector(legacyCuidTapped) forControlEvents:UIControlEventTouchUpInside];
        [footer addSubview:rawCuid];
    }

    self.tableView.tableFooterView = footer;
}
- (void)filterChanged:(UISegmentedControl *)seg {
    self.filterMode = seg.selectedSegmentIndex;
    [self applyFilter];
    [self.tableView reloadData];
}
- (void)copyTapped {
    NSString *text = self.report[@"plainText"] ?: @"";
    if (self.copyReport) self.copyReport(text);
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已复制"
                                                                   message:@"六级完整诊断自检报告已复制到剪贴板。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)shareTapped {
    if (self.shareReport) self.shareReport(self.report[@"plainText"] ?: @"");
}
- (void)resetTapped {
    if (self.resetCounters) self.resetCounters();
    [self reloadReport];
}
- (void)legacyCuidTapped {
    if (self.openLegacyCuidProbe) self.openLegacyCuidProbe();
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.filteredSections.count ? (NSInteger)self.filteredSections.count : 1;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (!self.filteredSections.count) return 1;
    return (NSInteger)[self.filteredSections[(NSUInteger)section][@"rows"] count];
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (!self.filteredSections.count) return nil;
    NSDictionary *sec = self.filteredSections[(NSUInteger)section];
    NSString *badge = sec[@"badge"];
    return badge.length ? [NSString stringWithFormat:@"%@  ·  %@", sec[@"title"], badge] : sec[@"title"];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.filteredSections.count) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        empty.textLabel.text = self.filterMode == 2 ? @"当前无异常项 ✓" : @"当前筛选条件下暂无记录";
        empty.textLabel.textAlignment = NSTextAlignmentCenter;
        empty.textLabel.textColor = UIColor.secondaryLabelColor;
        empty.textLabel.font = [UIFont systemFontOfSize:14];
        return empty;
    }
    NSDictionary *row = self.filteredSections[(NSUInteger)indexPath.section][@"rows"][(NSUInteger)indexPath.row];
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    NSString *st = row[@"state"] ?: @"off";
    UIColor *dotColor = [st isEqualToString:@"warn"] ? BDSTierBadgeColor(@"forbidden")
                      : ([st isEqualToString:@"ok"] ? [UIColor colorWithRed:0.08 green:0.65 blue:0.35 alpha:1]
                                                    : UIColor.tertiaryLabelColor);

    UIView *dot = [[UIView alloc] init];
    dot.translatesAutoresizingMaskIntoConstraints = NO;
    dot.backgroundColor = dotColor;
    dot.layer.cornerRadius = 4.5;

    UILabel *name = [[UILabel alloc] init];
    name.translatesAutoresizingMaskIntoConstraints = NO;
    name.text = row[@"name"] ?: @"";
    name.font = [UIFont boldSystemFontOfSize:14];
    name.textColor = [st isEqualToString:@"warn"] ? BDSTierBadgeColor(@"forbidden") : UIColor.labelColor;
    name.numberOfLines = 0;

    UILabel *right = [[UILabel alloc] init];
    right.translatesAutoresizingMaskIntoConstraints = NO;
    right.text = row[@"right"] ?: @"";
    right.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];
    right.textColor = [st isEqualToString:@"warn"] ? BDSTierBadgeColor(@"forbidden") : UIColor.secondaryLabelColor;
    [right setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [right setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UILabel *detail = [[UILabel alloc] init];
    detail.translatesAutoresizingMaskIntoConstraints = NO;
    detail.text = row[@"detail"] ?: @"";
    detail.font = [UIFont systemFontOfSize:12];
    detail.textColor = UIColor.secondaryLabelColor;
    detail.numberOfLines = 0;

    [cell.contentView addSubview:dot];
    [cell.contentView addSubview:name];
    [cell.contentView addSubview:right];
    [cell.contentView addSubview:detail];

    [NSLayoutConstraint activateConstraints:@[
        [dot.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:14],
        [dot.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:15],
        [dot.widthAnchor constraintEqualToConstant:9],
        [dot.heightAnchor constraintEqualToConstant:9],

        [right.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
        [right.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:11],

        [name.leadingAnchor constraintEqualToAnchor:dot.trailingAnchor constant:8],
        [name.trailingAnchor constraintLessThanOrEqualToAnchor:right.leadingAnchor constant:-8],
        [name.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:10],

        [detail.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
        [detail.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
        [detail.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:4],
        [detail.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-10],
    ]];
    return cell;
}
@end

#pragma mark - 八、辅助工具：自动上滑参数页（BDSSwipeParamsPage，仅插件 M）

@interface BDSSwipeParamsPage : UITableViewController <UITextFieldDelegate>
@property(nonatomic,assign) BOOL moveOn;
@property(nonatomic,assign) BOOL backOn;
@property(nonatomic,assign) BOOL tapOn;
@property(nonatomic,assign) NSInteger swipeMin;
@property(nonatomic,assign) NSInteger swipeMax;
@property(nonatomic,assign) NSInteger backMin;
@property(nonatomic,assign) NSInteger backMax;
@property(nonatomic,copy) void (^setMove)(BOOL on);
@property(nonatomic,copy) void (^setBack)(BOOL on);
@property(nonatomic,copy) void (^setTap)(BOOL on);
@property(nonatomic,copy) void (^saveSeconds)(NSString *key, NSInteger value);
@end

@implementation BDSSwipeParamsPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"参数";
    self.navigationItem.hidesBackButton = YES;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"返回"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(goBack)];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
}
- (void)goBack { [self.navigationController popViewControllerAnimated:YES]; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 3; }
- (UITextField *)bdsSecondsField:(NSInteger)value tag:(NSInteger)tag {
    UITextField *field = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 52, 28)];
    field.text = [NSString stringWithFormat:@"%ld", (long)value];
    field.tag = tag;
    field.delegate = self;
    field.keyboardType = UIKeyboardTypeNumberPad;
    field.textAlignment = NSTextAlignmentCenter;
    field.font = [UIFont systemFontOfSize:15];
    field.backgroundColor = UIColor.secondarySystemFillColor;
    field.layer.cornerRadius = 6;
    field.clipsToBounds = YES;
    return field;
}
- (UIButton *)bdsSwitch:(BOOL)on tag:(NSInteger)tag {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = tag;
    button.frame = CGRectMake(0, 0, 44, 28);
    button.backgroundColor = on ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    button.layer.cornerRadius = 7;
    button.layer.masksToBounds = YES;
    button.titleLabel.font = [UIFont boldSystemFontOfSize:14];
    [button setTitle:on ? @"开" : @"关" forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [button addTarget:self action:@selector(switchTapped:) forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.font = [UIFont boldSystemFontOfSize:15];
    title.text = @[@"上下滑", @"返回", @"点击"][(NSUInteger)indexPath.row];
    UILabel *hint = [[UILabel alloc] init];
    hint.translatesAutoresizingMaskIntoConstraints = NO;
    hint.font = [UIFont systemFontOfSize:12];
    hint.textColor = UIColor.secondaryLabelColor;
    hint.numberOfLines = 1;
    hint.adjustsFontSizeToFitWidth = YES;
    hint.minimumScaleFactor = 0.7;
    hint.text = @[@"100 次里 95 次向上，5 次向下", @"返回发现在主页就点击视频标签", @"看到播完的广告或领取弹窗再点"][(NSUInteger)indexPath.row];
    UIButton *toggle = [self bdsSwitch:(indexPath.row == 0 ? self.moveOn : (indexPath.row == 1 ? self.backOn : self.tapOn)) tag:indexPath.row];
    toggle.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:title];
    [cell.contentView addSubview:hint];
    [cell.contentView addSubview:toggle];
    NSMutableArray *constraints = [NSMutableArray arrayWithArray:@[
        [title.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [title.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:8],
        [title.widthAnchor constraintEqualToConstant:52],
        [toggle.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12],
        [toggle.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [toggle.widthAnchor constraintEqualToConstant:44],
        [toggle.heightAnchor constraintEqualToConstant:28],
        [hint.leadingAnchor constraintEqualToAnchor:title.trailingAnchor constant:8],
        [hint.trailingAnchor constraintEqualToAnchor:toggle.leadingAnchor constant:-8],
        [hint.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-8]
    ]];
    if (indexPath.row < 2) {
        UITextField *lo = [self bdsSecondsField:(indexPath.row == 0 ? self.swipeMin : self.backMin) tag:(indexPath.row == 0 ? 1 : 3)];
        UITextField *hi = [self bdsSecondsField:(indexPath.row == 0 ? self.swipeMax : self.backMax) tag:(indexPath.row == 0 ? 2 : 4)];
        UILabel *dash = [[UILabel alloc] init];
        dash.translatesAutoresizingMaskIntoConstraints = NO;
        dash.text = @"–";
        dash.font = [UIFont systemFontOfSize:13];
        dash.textColor = UIColor.secondaryLabelColor;
        UILabel *unit = [[UILabel alloc] init];
        unit.translatesAutoresizingMaskIntoConstraints = NO;
        unit.text = @"秒";
        unit.font = [UIFont systemFontOfSize:13];
        unit.textColor = UIColor.secondaryLabelColor;
        for (UIView *view in @[lo, hi, dash, unit]) {
            view.translatesAutoresizingMaskIntoConstraints = NO;
            [cell.contentView addSubview:view];
        }
        [constraints addObjectsFromArray:@[
            [lo.leadingAnchor constraintEqualToAnchor:title.trailingAnchor constant:8],
            [lo.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:8],
            [lo.widthAnchor constraintEqualToConstant:52],
            [lo.heightAnchor constraintEqualToConstant:28],
            [dash.leadingAnchor constraintEqualToAnchor:lo.trailingAnchor constant:4],
            [dash.centerYAnchor constraintEqualToAnchor:lo.centerYAnchor],
            [hi.leadingAnchor constraintEqualToAnchor:dash.trailingAnchor constant:4],
            [hi.centerYAnchor constraintEqualToAnchor:lo.centerYAnchor],
            [hi.widthAnchor constraintEqualToConstant:52],
            [hi.heightAnchor constraintEqualToConstant:28],
            [unit.leadingAnchor constraintEqualToAnchor:hi.trailingAnchor constant:4],
            [unit.centerYAnchor constraintEqualToAnchor:lo.centerYAnchor],
            [hint.topAnchor constraintEqualToAnchor:lo.bottomAnchor constant:4]
        ]];
    } else {
        [constraints addObject:[hint.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:12]];
    }
    [NSLayoutConstraint activateConstraints:constraints];
    return cell;
}
- (void)switchTapped:(UIButton *)sender {
    BOOL on = ![sender.currentTitle isEqualToString:@"开"];
    if (sender.tag == 0) { self.moveOn = on; if (self.setMove) self.setMove(on); }
    else if (sender.tag == 1) { self.backOn = on; if (self.setBack) self.setBack(on); }
    else { self.tapOn = on; if (self.setTap) self.setTap(on); }
    sender.backgroundColor = on ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    [sender setTitle:on ? @"开" : @"关" forState:UIControlStateNormal];
}
- (void)secondsEnded:(UITextField *)field {
    NSInteger n = field.text.integerValue;
    NSString *key = nil;
    NSInteger *slot = NULL;
    NSInteger other = 0;
    BOOL isMin = YES;
    if (field.tag == 1) { key = @"swipeMinSeconds"; slot = &_swipeMin; other = self.swipeMax; }
    else if (field.tag == 2) { key = @"swipeMaxSeconds"; slot = &_swipeMax; other = self.swipeMin; isMin = NO; }
    else if (field.tag == 3) { key = @"backMinSeconds"; slot = &_backMin; other = self.backMax; }
    else { key = @"backMaxSeconds"; slot = &_backMax; other = self.backMin; isMin = NO; }
    BOOL ok = n >= 1 && n <= 7200 && ((isMin && n < other) || (!isMin && n > other));
    if (!ok) { field.text = [NSString stringWithFormat:@"%ld", (long)*slot]; return; }
    *slot = n;
    if (self.saveSeconds) self.saveSeconds(key, n);
}
- (void)textFieldDidEndEditing:(UITextField *)textField { [self secondsEnded:textField]; }
@end
#endif
