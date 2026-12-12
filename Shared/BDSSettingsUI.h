#import <UIKit/UIKit.h>
#import <math.h>
#import "BDSConfigPolicy.h"

static UIColor *BDSRandomButtonColor(NSUInteger index) {
    return @[[UIColor colorWithRed:0.82 green:0.17 blue:0.23 alpha:1],
             [UIColor colorWithRed:0.10 green:0.50 blue:0.28 alpha:1],
             [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1]][MIN(index,2)];
}

@interface BDSActionPage : UITableViewController
@property(nonatomic,copy) NSArray<NSDictionary *> *items;
@property(nonatomic,copy) NSArray<NSArray<NSNumber *> *> *rowGroups;
@property(nonatomic,copy) NSString *pageSummary;
@property(nonatomic,copy) NSString *summaryLead;
@property(nonatomic,copy) NSString *summaryRest;
@property(nonatomic,copy) NSString *udidText;
@property(nonatomic,copy) NSString *machineCodeText;
@property(nonatomic,assign) BOOL swipeOn;
@property(nonatomic,copy) NSString *(^summaryProvider)(void);
@property(nonatomic,copy) void (^captureScreen)(void);
@property(nonatomic,assign) BOOL diandianOn;
@property(nonatomic,copy) void (^toggleDiandian)(void);
@property(nonatomic,copy) void (^toggleSwipe)(void);
@property(nonatomic,copy) void (^openSwipeParams)(void);
@end
@implementation BDSActionPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight=56;
    self.tableView.sectionHeaderHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedSectionHeaderHeight=250;
    self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(close)];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(self.summaryProvider) self.pageSummary=self.summaryProvider();
    [self.tableView reloadData];
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)usesCompactActionRow { return !self.rowGroups.count && self.items.count==7; }
- (NSArray<NSArray<NSNumber *> *> *)resolvedRows {
    if(self.rowGroups.count) return self.rowGroups;
    if([self usesCompactActionRow]) return @[@[@0],@[@1],@[@2],@[@3,@4,@5],@[@6]];
    NSMutableArray *rows=[NSMutableArray array];
    for(NSUInteger i=0;i<self.items.count;i++) [rows addObject:@[@(i)]];
    return rows;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return [self resolvedRows].count; }
- (CGFloat)bdsTextHeight:(NSString *)text width:(CGFloat)width {
    CGRect bounds=[text ?: @"" boundingRectWithSize:CGSizeMake(MAX(80,width),CGFLOAT_MAX)
                                            options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading
                                         attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:14]}
                                            context:nil];
    return ceil(bounds.size.height);
}
- (void)bdsSplitRest:(NSString **)advancedOut lower:(NSString **)lowerOut {
    NSString *rest=self.summaryRest ?: @"";
    NSRange marker=[rest rangeOfString:@"定向指纹："];
    if(marker.location==NSNotFound) {
        if(advancedOut) *advancedOut=rest;
        if(lowerOut) *lowerOut=@"";
        return;
    }
    if(advancedOut) *advancedOut=[[rest substringToIndex:marker.location] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(lowerOut) *lowerOut=[rest substringFromIndex:marker.location];
}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    CGFloat full=MAX(120, CGRectGetWidth(tableView.bounds)-48);
    CGFloat sideWidth=MAX(80, full-88);
    NSString *advanced=nil,*lower=nil;
    [self bdsSplitRest:&advanced lower:&lower];
    CGFloat code = self.machineCodeText.length ? 22 : 0;
    return 12+[self bdsTextHeight:self.summaryLead width:full]+10+[self bdsTextHeight:advanced width:sideWidth]+10+[self bdsTextHeight:lower width:sideWidth]+28+code;
}
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray<NSNumber *> *group=[self resolvedRows][indexPath.row];
    BOOL shortRow=YES;
    for(NSNumber *index in group) {
        if(![self.items[index.unsignedIntegerValue][@"short"] boolValue]) { shortRow=NO; break; }
    }
    if(shortRow && group.count) return 40;
    return 56;
}
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    CGFloat height=[self tableView:tableView heightForHeaderInSection:section];
    UIView *header=[[UIView alloc] initWithFrame:CGRectMake(0,0,CGRectGetWidth(tableView.bounds),height)];
    UIView *card=[[UIView alloc] initWithFrame:CGRectMake(8,6,CGRectGetWidth(header.bounds)-16,height-12)];
    card.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    card.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;
    card.layer.cornerRadius=13;
    card.layer.masksToBounds=YES;
    CGFloat cardWidth=CGRectGetWidth(card.bounds);
    NSString *advanced=nil,*lower=nil;
    [self bdsSplitRest:&advanced lower:&lower];
    CGFloat leadHeight=[self bdsTextHeight:self.summaryLead width:cardWidth-32];
    UILabel *lead=[[UILabel alloc] initWithFrame:CGRectMake(16,12,cardWidth-32,leadHeight)];
    lead.numberOfLines=0;
    lead.font=[UIFont systemFontOfSize:14];
    lead.textColor=UIColor.labelColor;
    lead.text=self.summaryLead;
    [card addSubview:lead];
    CGFloat advancedTop=12+leadHeight+10;
    CGFloat advancedHeight=[self bdsTextHeight:advanced width:cardWidth-32-88];
    UILabel *advancedLabel=[[UILabel alloc] initWithFrame:CGRectMake(16,advancedTop,cardWidth-32-88,advancedHeight)];
    advancedLabel.numberOfLines=0;
    advancedLabel.font=[UIFont systemFontOfSize:14];
    advancedLabel.textColor=UIColor.labelColor;
    advancedLabel.text=advanced;
    [card addSubview:advancedLabel];
    CGFloat lowerTop=advancedTop+advancedHeight+10;
    CGFloat lowerHeight=[self bdsTextHeight:lower width:cardWidth-32-88];
    UILabel *rest=[[UILabel alloc] initWithFrame:CGRectMake(16,lowerTop,cardWidth-32-88,lowerHeight)];
    rest.numberOfLines=0;
    rest.font=[UIFont systemFontOfSize:14];
    rest.textColor=UIColor.labelColor;
    rest.text=lower;
    [card addSubview:rest];
    if(self.machineCodeText.length) {
        UILabel *code=[[UILabel alloc] initWithFrame:CGRectMake(16, CGRectGetHeight(card.bounds)-8-18, cardWidth-32, 18)];
        code.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleTopMargin;
        code.text=self.machineCodeText;
        code.font=[UIFont systemFontOfSize:14];
        code.textAlignment=NSTextAlignmentCenter;
        code.textColor=UIColor.labelColor;
        code.adjustsFontSizeToFitWidth=YES;
        code.minimumScaleFactor=0.7;
        [card addSubview:code];
    }
    UIButton *swipe=[UIButton buttonWithType:UIButtonTypeSystem];
    CGFloat swipeY=advancedTop+(advancedHeight>36 ? (advancedHeight-36)/2 : 0);
    swipe.frame=CGRectMake(cardWidth-16-72, swipeY, 72, 36);
    swipe.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin;
    swipe.backgroundColor=self.swipeOn ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    swipe.layer.cornerRadius=8;
    swipe.layer.masksToBounds=YES;
    swipe.titleLabel.font=[UIFont boldSystemFontOfSize:15];
    [swipe setTitle:@"上滑" forState:UIControlStateNormal];
    [swipe setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [swipe addTarget:self action:@selector(swipeTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:swipe];
    UIButton *params=[UIButton buttonWithType:UIButtonTypeSystem];
    params.frame=CGRectMake(cardWidth-16-72, lowerTop, 72, 36);
    params.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin;
    params.backgroundColor=[UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1];
    params.layer.cornerRadius=8;
    params.layer.masksToBounds=YES;
    params.titleLabel.font=[UIFont boldSystemFontOfSize:15];
    [params setTitle:@"参数" forState:UIControlStateNormal];
    [params setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [params addTarget:self action:@selector(paramsTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:params];
    if(self.captureScreen) {
        CGFloat shotBottomGap=self.machineCodeText.length ? 14+22 : 14;
        CGFloat btnW=68;
        CGFloat btnY=CGRectGetHeight(card.bounds)-shotBottomGap-36;
        UIButton *dot=[UIButton buttonWithType:UIButtonTypeSystem];
        dot.frame=CGRectMake(cardWidth-16-btnW-6-btnW, btnY, btnW, 36);
        dot.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleTopMargin;
        dot.backgroundColor=self.diandianOn ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
        dot.layer.cornerRadius=8;
        dot.layer.masksToBounds=YES;
        dot.titleLabel.font=[UIFont boldSystemFontOfSize:15];
        [dot setTitle:@"点点" forState:UIControlStateNormal];
        [dot setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        [dot addTarget:self action:@selector(diandianTapped) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:dot];
        UIButton *shot=[UIButton buttonWithType:UIButtonTypeSystem];
        shot.frame=CGRectMake(cardWidth-16-btnW, btnY, btnW, 36);
        shot.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleTopMargin;
        shot.backgroundColor=[UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1];
        shot.layer.cornerRadius=8;
        shot.layer.masksToBounds=YES;
        shot.titleLabel.font=[UIFont boldSystemFontOfSize:15];
        [shot setTitle:@"截屏" forState:UIControlStateNormal];
        [shot setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        [shot addTarget:self action:@selector(captureScreenTapped) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:shot];
    }
    [header addSubview:card];
    return header;
}
- (void)swipeTapped {
    if(self.toggleSwipe) self.toggleSwipe();
}
- (void)paramsTapped {
    if(self.openSwipeParams) self.openSwipeParams();
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.backgroundColor=UIColor.clearColor;
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    NSArray<NSNumber *> *group=[self resolvedRows][indexPath.row];
    if(group.count>1) {
        UIStackView *row=[[UIStackView alloc] init];
        row.translatesAutoresizingMaskIntoConstraints=NO;
        row.axis=UILayoutConstraintAxisHorizontal;
        row.distribution=UIStackViewDistributionFillEqually;
        row.spacing=6;
        for(NSNumber *index in group) {
            NSUInteger i=index.unsignedIntegerValue;
            UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
            button.tag=i;
            UIColor *color=self.items[i][@"color"];
            button.backgroundColor=color ?: UIColor.secondarySystemGroupedBackgroundColor;
            button.layer.cornerRadius=11;
            button.layer.masksToBounds=YES;
            button.titleLabel.font=[UIFont boldSystemFontOfSize:15];
            button.titleLabel.adjustsFontSizeToFitWidth=YES;
            button.titleLabel.minimumScaleFactor=0.72;
            [button setTitle:self.items[i][@"title"] forState:UIControlStateNormal];
            [button setTitleColor:(color ? UIColor.whiteColor : UIColor.labelColor) forState:UIControlStateNormal];
            [button addTarget:self action:@selector(runCompactAction:) forControlEvents:UIControlEventTouchUpInside];
            [row addArrangedSubview:button];
        }
        [cell.contentView addSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:8],
            [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-8],
            [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:5],
            [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-5]]];
        return cell;
    }
    NSUInteger itemIndex=group[0].unsignedIntegerValue;
    NSDictionary *item=self.items[itemIndex];
    UILabel *label=[[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints=NO;
    label.text=item[@"title"];
    label.font=[UIFont boldSystemFontOfSize:16];
    label.textAlignment=NSTextAlignmentCenter;
    label.adjustsFontSizeToFitWidth=YES;
    label.minimumScaleFactor=0.7;
    label.backgroundColor=item[@"color"] ?: UIColor.secondarySystemGroupedBackgroundColor;
    label.textColor=item[@"color"] ? UIColor.whiteColor : UIColor.labelColor;
    label.layer.cornerRadius=11;
    label.layer.masksToBounds=YES;
    [cell.contentView addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:8],
        [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-8],
        [label.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:5],
        [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-5]]];
    return cell;
}
- (void)runCompactAction:(UIButton *)sender {
    if(sender.tag>=self.items.count) return;
    void (^action)(void)=self.items[sender.tag][@"action"];
    if(action) action();
}
- (void)captureScreenTapped {
    if(self.captureScreen) self.captureScreen();
}
- (void)diandianTapped {
    if(self.toggleDiandian) self.toggleDiandian();
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray<NSNumber *> *group=[self resolvedRows][indexPath.row];
    if(group.count!=1) return;
    NSUInteger itemIndex=group[0].unsignedIntegerValue;
    void (^action)(void)=self.items[itemIndex][@"action"];
    if(action) action();
}
@end

@interface BDSAssociationPage : UITableViewController
@property(nonatomic,copy) NSDictionary *configuration;
@property(nonatomic,copy) BOOL (^saveChanges)(NSDictionary *);
@property(nonatomic,copy) void (^editParameters)(NSUInteger);
@property(nonatomic,strong) NSMutableIndexSet *expanded;
@end
@implementation BDSAssociationPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"反关联设置";
    self.expanded=[NSMutableIndexSet indexSetWithIndex:0];
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=56;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self.expanded containsIndex:section] ? BDSSettingGroups()[section].count+(self.editParameters?1:0) : 0;
}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 52; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
    button.tag=section;
    button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;
    UIButtonConfiguration *style=[UIButtonConfiguration plainButtonConfiguration];
    style.contentInsets=NSDirectionalEdgeInsetsMake(0,16,0,16);
    button.configuration=style;
    button.titleLabel.font=[UIFont boldSystemFontOfSize:17];
    NSString *name=@[@"基础参数",@"高级参数",@"反关联参数"][section];
    [button setTitle:[NSString stringWithFormat:@"%@  %@",[self.expanded containsIndex:section]?@"▾":@"▸",name] forState:UIControlStateNormal];
    [button addTarget:self action:@selector(toggleGroup:) forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)toggleGroup:(UIButton *)sender {
    if([self.expanded containsIndex:sender.tag]) [self.expanded removeIndex:sender.tag];
    else [self.expanded addIndex:sender.tag];
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:sender.tag] withRowAnimation:UITableViewRowAnimationAutomatic];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if(section==0) return @"常规开关在首次初始化时开启，后续保留手动选择。";
    if(section==1 && [self.expanded containsIndex:1]) return @"标注默认关闭的 4 项保持关闭，需要时单独调整。";
    if(section==2) return @"修改后彻底关闭百度再打开。";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSArray *group=BDSSettingGroups()[indexPath.section];
    if(indexPath.row>=group.count) {
        cell.textLabel.text=@"编辑参数"; cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator; return cell;
    }
    NSDictionary *item=group[indexPath.row];
    cell.textLabel.text=item[@"name"];
    cell.textLabel.numberOfLines=0;
    cell.detailTextLabel.text=item[@"note"] ?: ([item[@"off"] boolValue]?@"默认关闭":nil);
    cell.detailTextLabel.numberOfLines=0;
    UISwitch *toggle=[[UISwitch alloc] init];
    toggle.on=[self.configuration[item[@"key"]] boolValue];
    toggle.tag=indexPath.section*100+indexPath.row;
    toggle.accessibilityLabel=item[@"name"];
    [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView=toggle;
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSwitch:(UISwitch *)sender {
    NSString *key=BDSSettingGroups()[sender.tag/100][sender.tag%100][@"key"];
    NSDictionary *changes=@{key:@(sender.on)};
    if(self.saveChanges && self.saveChanges(changes)) {
        NSMutableDictionary *updated=[self.configuration mutableCopy]; [updated addEntriesFromDictionary:changes]; self.configuration=updated;
    } else {
        sender.on=!sender.on;
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"保存失败" message:@"设置没有完整写入，请返回后刷新再试。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if(indexPath.row==BDSSettingGroups()[indexPath.section].count && self.editParameters) self.editParameters(indexPath.section);
}
@end

@interface BDSTargetedPage : UITableViewController
@property(nonatomic,strong) NSMutableSet<NSString *> *selection;
@property(nonatomic,copy) BOOL (^selectionChanged)(NSSet<NSString *> *);
@property(nonatomic,copy) void (^randomize)(void);
@end
@implementation BDSTargetedPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"定向指纹参数";
    self.tableView.rowHeight=56;
    if(!self.selection) self.selection=[NSMutableSet set];
    UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
    button.frame=CGRectMake(0,0,320,52);
    button.backgroundColor=BDSRandomButtonColor(2);
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [button setTitle:@"一键随机定向指纹参数" forState:UIControlStateNormal];
    button.titleLabel.font=[UIFont boldSystemFontOfSize:16];
    [button addTarget:self action:@selector(runRandom) forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView=button;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return @"选择需要随机的项目；只更换已选项目的参数。"; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 5; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text=@[@"系统版本参数",@"机型标识参数",@"屏幕参数",@"User-Agent 参数",@"Push 参数"][indexPath.row];
    UISwitch *toggle=[[UISwitch alloc] init]; toggle.tag=indexPath.row;
    toggle.on=[self.selection containsObject:BDSSelectedTargetKeys()[indexPath.row]];
    [toggle addTarget:self action:@selector(changeSelection:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView=toggle; cell.selectionStyle=UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSelection:(UISwitch *)sender {
    NSString *key=BDSSelectedTargetKeys()[sender.tag];
    NSMutableSet *next=[self.selection mutableCopy];
    if(sender.on) [next addObject:key]; else [next removeObject:key];
    if(!self.selectionChanged || self.selectionChanged(next)) self.selection=next;
    else sender.on=!sender.on;
}
- (void)runRandom {
    if(!self.selection.count) {
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"尚未选择项目" message:@"请先开启至少一项。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil]; return;
    }
    if(self.randomize) self.randomize();
}
@end

// 设备标识(CUID) 页面：一个总开关 + 5 个子开关（v10.27.04）。
@interface BDSCuidPage : UITableViewController
@property(nonatomic,copy) NSDictionary *configuration;
@property(nonatomic,copy) BOOL (^saveChanges)(NSDictionary *);
@end
@implementation BDSCuidPage
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"设备标识(CUID)";
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=56;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section==0 ? 1 : BDSCuidSlotKeys().count;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section==0 ? @"总开关" : @"子项（默认关，可单独开）";
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section==0) return @"默认关。在极速里面打开这一页就能设，不用另装管理器。开了之后，勾选的标识按容器分开。已经开过的容器不会因此重置换新。改完彻底关掉极速再重开。";
    return @"主 CUID 与 IID 物理上共用一套钥匙串，建议一起开/关；统计 CUID、PPA、UTDID 可独立。改完彻底杀进程、Crane 重开。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    UISwitch *toggle=[[UISwitch alloc] init];
    cell.detailTextLabel.numberOfLines=0;
    if (indexPath.section==0) {
        cell.textLabel.text=@"设备标识(CUID)隔离";
        cell.detailTextLabel.text=@"总开关。在极速自己的面板里打开，不用另装管理器";
        toggle.on=[self.configuration[@"cuidIsolation"] boolValue];
        toggle.tag=0;
    } else {
        NSArray *names=@[@"主 CUID",@"安装标识 IID",@"统计 CUID (MTJ)",@"PPA CUID",@"UTDID"];
        NSArray *notes=@[@"主设备标识，51 位",
                        @"安装标识，与主 CUID 物理绑定",
                        @"统计 SDK 用，存跨容器剪贴板",
                        @"运行时设备指纹，容器相关",
                        @"阿里 OpenUDID，36 位"];
        NSString *slot=BDSCuidSlotKeys()[indexPath.row];
        cell.textLabel.text=names[indexPath.row];
        cell.detailTextLabel.text=notes[indexPath.row];
        toggle.on=BDSCuidChildEnabled(self.configuration, slot);
        toggle.tag=100+indexPath.row;
    }
    [toggle addTarget:self action:@selector(changeSwitch:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView=toggle;
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)changeSwitch:(UISwitch *)sender {
    NSString *key = (sender.tag==0)
        ? @"cuidIsolation"
        : BDSCuidChildKeyForSlot(BDSCuidSlotKeys()[sender.tag-100]);
    NSDictionary *changes=@{key:@(sender.on)};
    if (self.saveChanges && self.saveChanges(changes)) {
        NSMutableDictionary *updated=[self.configuration mutableCopy];
        [updated addEntriesFromDictionary:changes];
        self.configuration=updated;
    } else {
        sender.on=!sender.on;
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"保存失败" message:@"设置没有完整写入，请返回后刷新再试。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
@end

#if !BDS_MANAGER_BUILD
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
    self.title=@"参数";
    self.navigationItem.hidesBackButton=YES;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"返回" style:UIBarButtonItemStylePlain target:self action:@selector(goBack)];
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=64;
    self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
}
- (void)goBack { [self.navigationController popViewControllerAnimated:YES]; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 3; }
- (UITextField *)bdsSecondsField:(NSInteger)value tag:(NSInteger)tag {
    UITextField *field=[[UITextField alloc] initWithFrame:CGRectMake(0,0,52,28)];
    field.text=[NSString stringWithFormat:@"%ld",(long)value];
    field.tag=tag;
    field.delegate=self;
    field.keyboardType=UIKeyboardTypeNumberPad;
    field.textAlignment=NSTextAlignmentCenter;
    field.font=[UIFont systemFontOfSize:15];
    field.backgroundColor=UIColor.secondarySystemFillColor;
    field.layer.cornerRadius=6;
    field.clipsToBounds=YES;
    return field;
}
- (UIButton *)bdsSwitch:(BOOL)on tag:(NSInteger)tag {
    UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
    button.tag=tag;
    button.frame=CGRectMake(0,0,44,28);
    button.backgroundColor=on ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    button.layer.cornerRadius=7;
    button.layer.masksToBounds=YES;
    button.titleLabel.font=[UIFont boldSystemFontOfSize:14];
    [button setTitle:on ? @"开" : @"关" forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [button addTarget:self action:@selector(switchTapped:) forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    cell.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;
    UILabel *title=[[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints=NO;
    title.font=[UIFont boldSystemFontOfSize:15];
    title.text=@[@"上下滑",@"返回",@"点击"][indexPath.row];
    UILabel *hint=[[UILabel alloc] init];
    hint.translatesAutoresizingMaskIntoConstraints=NO;
    hint.font=[UIFont systemFontOfSize:12];
    hint.textColor=UIColor.secondaryLabelColor;
    hint.numberOfLines=1;
    hint.adjustsFontSizeToFitWidth=YES;
    hint.minimumScaleFactor=0.7;
    hint.text=@[@"100 次里 95 次向上，5 次向下",@"返回发现在主页就点击视频标签",@"看到播完的广告或领取弹窗再点"][indexPath.row];
    UIButton *toggle=[self bdsSwitch:(indexPath.row==0?self.moveOn:(indexPath.row==1?self.backOn:self.tapOn)) tag:indexPath.row];
    toggle.translatesAutoresizingMaskIntoConstraints=NO;
    [cell.contentView addSubview:title];
    [cell.contentView addSubview:hint];
    [cell.contentView addSubview:toggle];
    NSMutableArray *constraints=[NSMutableArray arrayWithArray:@[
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
    if(indexPath.row<2) {
        UITextField *lo=[self bdsSecondsField:(indexPath.row==0?self.swipeMin:self.backMin) tag:(indexPath.row==0?1:3)];
        UITextField *hi=[self bdsSecondsField:(indexPath.row==0?self.swipeMax:self.backMax) tag:(indexPath.row==0?2:4)];
        UILabel *dash=[[UILabel alloc] init];
        dash.translatesAutoresizingMaskIntoConstraints=NO;
        dash.text=@"–";
        dash.font=[UIFont systemFontOfSize:13];
        dash.textColor=UIColor.secondaryLabelColor;
        UILabel *unit=[[UILabel alloc] init];
        unit.translatesAutoresizingMaskIntoConstraints=NO;
        unit.text=@"秒";
        unit.font=[UIFont systemFontOfSize:13];
        unit.textColor=UIColor.secondaryLabelColor;
        for(UIView *view in @[lo,hi,dash,unit]) {
            view.translatesAutoresizingMaskIntoConstraints=NO;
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
    BOOL on=![sender.currentTitle isEqualToString:@"开"];
    if(sender.tag==0) { self.moveOn=on; if(self.setMove) self.setMove(on); }
    else if(sender.tag==1) { self.backOn=on; if(self.setBack) self.setBack(on); }
    else { self.tapOn=on; if(self.setTap) self.setTap(on); }
    sender.backgroundColor=on ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    [sender setTitle:on ? @"开" : @"关" forState:UIControlStateNormal];
}
- (void)secondsEnded:(UITextField *)field {
    NSInteger n=field.text.integerValue;
    NSString *key=nil;
    NSInteger *slot=NULL;
    NSInteger other=0;
    BOOL isMin=YES;
    if(field.tag==1) { key=@"swipeMinSeconds"; slot=&_swipeMin; other=self.swipeMax; }
    else if(field.tag==2) { key=@"swipeMaxSeconds"; slot=&_swipeMax; other=self.swipeMin; isMin=NO; }
    else if(field.tag==3) { key=@"backMinSeconds"; slot=&_backMin; other=self.backMax; }
    else { key=@"backMaxSeconds"; slot=&_backMax; other=self.backMin; isMin=NO; }
    BOOL ok=n>=1 && n<=7200 && ((isMin && n<other) || (!isMin && n>other));
    if(!ok) { field.text=[NSString stringWithFormat:@"%ld",(long)*slot]; return; }
    *slot=n;
    if(self.saveSeconds) self.saveSeconds(key, n);
}
- (void)textFieldDidEndEditing:(UITextField *)textField { [self secondsEnded:textField]; }
@end
#endif
