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
@property(nonatomic,assign) BOOL swipeOn;
@property(nonatomic,copy) NSString *(^summaryProvider)(void);
@property(nonatomic,copy) void (^captureScreen)(void);
@property(nonatomic,copy) void (^toggleSwipe)(void);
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
    CGFloat lowerWidth=MAX(80, full-88);
    NSString *advanced=nil,*lower=nil;
    [self bdsSplitRest:&advanced lower:&lower];
    return 12+[self bdsTextHeight:self.summaryLead width:full]+10+[self bdsTextHeight:advanced width:full]+10+[self bdsTextHeight:lower width:lowerWidth]+28;
}
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray<NSNumber *> *group=[self resolvedRows][indexPath.row];
    if(group.count==1 && [self.items[group[0].unsignedIntegerValue][@"title"] isEqualToString:@"关闭"]) return 74;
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
    CGFloat advancedHeight=[self bdsTextHeight:advanced width:cardWidth-32];
    UILabel *advancedLabel=[[UILabel alloc] initWithFrame:CGRectMake(16,advancedTop,cardWidth-32,advancedHeight)];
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
    UIButton *swipe=[UIButton buttonWithType:UIButtonTypeSystem];
    swipe.frame=CGRectMake(cardWidth-16-72, lowerTop, 72, 36);
    swipe.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin;
    swipe.backgroundColor=self.swipeOn ? [UIColor colorWithRed:0.08 green:0.38 blue:0.84 alpha:1] : [UIColor colorWithWhite:0.62 alpha:1];
    swipe.layer.cornerRadius=8;
    swipe.layer.masksToBounds=YES;
    swipe.titleLabel.font=[UIFont boldSystemFontOfSize:15];
    [swipe setTitle:@"滑屏" forState:UIControlStateNormal];
    [swipe setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [swipe addTarget:self action:@selector(swipeTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:swipe];
    if(self.captureScreen) {
        UIButton *shot=[UIButton buttonWithType:UIButtonTypeSystem];
        shot.frame=CGRectMake(cardWidth-16-72, CGRectGetHeight(card.bounds)-14-36, 72, 36);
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
            button.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;
            button.layer.cornerRadius=11;
            button.layer.masksToBounds=YES;
            button.titleLabel.font=[UIFont boldSystemFontOfSize:15];
            button.titleLabel.adjustsFontSizeToFitWidth=YES;
            button.titleLabel.minimumScaleFactor=0.72;
            [button setTitle:self.items[i][@"title"] forState:UIControlStateNormal];
            [button setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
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
    BOOL closeRow=[item[@"title"] isEqualToString:@"关闭"];
    UILabel *udid=nil;
    if(closeRow) {
        udid=[[UILabel alloc] init];
        udid.translatesAutoresizingMaskIntoConstraints=NO;
        udid.text=self.udidText;
        udid.font=[UIFont systemFontOfSize:11];
        udid.textAlignment=NSTextAlignmentCenter;
        udid.textColor=UIColor.secondaryLabelColor;
        udid.numberOfLines=1;
        udid.adjustsFontSizeToFitWidth=YES;
        udid.minimumScaleFactor=0.45;
        [cell.contentView addSubview:udid];
    }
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
    if(udid) {
        [NSLayoutConstraint activateConstraints:@[
            [udid.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:8],
            [udid.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-8],
            [udid.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
            [udid.heightAnchor constraintEqualToConstant:18],
            [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:8],
            [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-8],
            [label.topAnchor constraintEqualToAnchor:udid.bottomAnchor constant:2],
            [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-5]]];
    } else {
        [NSLayoutConstraint activateConstraints:@[
            [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:8],
            [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-8],
            [label.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:5],
            [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-5]]];
    }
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
    if (sender.tag/100 == 2 && !sender.on) {
        sender.on = YES;
        return;
    }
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
