#import "PMSettingsViewController.h"
#import "PMSettings.h"
#import "PMTheme.h"
#import "PMCacheManager.h"

@interface PMSettingsViewController ()
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, assign) NSInteger activeSheetTag;
@property (nonatomic, assign) NSInteger activeAlertTag;
@end

@implementation PMSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];

    CGFloat top = [PMTheme topInset];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, top, w, 46)];
    header.backgroundColor = [PMTheme surfaceColor];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    backBtn.frame = CGRectMake(6, 5, 36, 36);
    [backBtn setImage:[PMTheme icon:PMIconBack size:22 color:[PMTheme primaryTextColor]] forState:UIControlStateNormal];
    [backBtn addTarget:self action:@selector(dismissSelf) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:backBtn];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(48, 0, w - 96, 46)];
    titleLbl.backgroundColor = [UIColor clearColor];
    titleLbl.textColor = [PMTheme primaryTextColor];
    titleLbl.font = [UIFont boldSystemFontOfSize:17];
    titleLbl.textAlignment = NSTextAlignmentCenter;
    titleLbl.text = @"设置与音源";
    [header addSubview:titleLbl];
    [self.view addSubview:header];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 46, w, h - top - 46) style:UITableViewStyleGrouped];
    self.tableView.backgroundColor = [PMTheme backgroundColor];
    self.tableView.backgroundView = nil;
    self.tableView.separatorColor = [PMTheme dividerColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}

- (void)dismissSelf {
    [self dismissModalViewControllerAnimated:YES];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4; // Search / Lyric / Artist / Bitrate
    if (section == 1) return 3; // Translation / LowPower / ForceHTTP
    return 3;                   // Kuwo URL / NetEase URL / Clear Cache
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"音源与音质（中国大陆直连优化）";
    if (section == 1) return @"老设备省电与体验";
    return @"接口地址与离线缓存";
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tableView.bounds.size.width, 32)];
    v.backgroundColor = [UIColor clearColor];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, 10, tableView.bounds.size.width - 32, 18)];
    l.backgroundColor = [UIColor clearColor];
    l.textColor = [PMTheme secondaryTextColor];
    l.font = [UIFont boldSystemFontOfSize:12];
    l.text = [self tableView:tableView titleForHeaderInSection:section];
    [v addSubview:l];
    return v;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 32.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PMSetCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
        cell.backgroundColor = [PMTheme cardColor];
        cell.textLabel.textColor = [PMTheme primaryTextColor];
        cell.textLabel.font = [UIFont systemFontOfSize:14];
        cell.detailTextLabel.textColor = [PMTheme accentGreen];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13];
        cell.selectionStyle = UITableViewCellSelectionStyleGray;
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    PMSettings *s = [PMSettings sharedSettings];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"搜索主数据源";
            cell.detailTextLabel.text = PMAPISourceName(s.searchSource);
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"歌词与翻译源";
            cell.detailTextLabel.text = PMAPISourceName(s.lyricSource);
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"歌手作品页源";
            cell.detailTextLabel.text = PMAPISourceName(s.artistSource);
        } else {
            cell.textLabel.text = @"播放/缓存音质";
            cell.detailTextLabel.text = [s.bitrate isEqualToString:@"320kmp3"] ? @"320k MP3" : @"128k MP3 (省电)";
        }
    } else if (indexPath.section == 1) {
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.detailTextLabel.text = @"";
        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
        if ([sw respondsToSelector:@selector(setOnTintColor:)]) {
            sw.onTintColor = [PMTheme accentGreen];
        }
        sw.tag = indexPath.row;
        [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        if (indexPath.row == 0) {
            cell.textLabel.text = @"显示双语歌词翻译";
            sw.on = s.showLyricTranslation;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"小电池省电模式";
            sw.on = s.lowPowerMode;
        } else {
            cell.textLabel.text = @"强制 HTTP（兼容 iOS 5/6）";
            sw.on = s.forceHTTP;
        }
        cell.accessoryView = sw;
    } else {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"主播放桥接 API";
            cell.detailTextLabel.text = s.kuwoBaseURL;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"网易云 API 地址";
            cell.detailTextLabel.text = s.neteaseBaseURL;
        } else {
            cell.textLabel.text = @"清理所有离线缓存";
            cell.detailTextLabel.text = [[PMCacheManager sharedManager] formattedCacheSize];
        }
    }
    return cell;
}

- (void)switchChanged:(UISwitch *)sw {
    PMSettings *s = [PMSettings sharedSettings];
    if (sw.tag == 0) s.showLyricTranslation = sw.on;
    else if (sw.tag == 1) s.lowPowerMode = sw.on;
    else if (sw.tag == 2) s.forceHTTP = sw.on;
    [s save];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        self.activeSheetTag = indexPath.row;
        UIActionSheet *sheet = nil;
        if (indexPath.row == 0 || indexPath.row == 2) {
            sheet = [[UIActionSheet alloc] initWithTitle:@"选择数据源"
                                                delegate:self
                                       cancelButtonTitle:@"取消"
                                  destructiveButtonTitle:nil
                                       otherButtonTitles:@"酷我 (Kuwo)", @"网易云 (NetEase)", @"酷狗 (Kugou)", @"iTunes (中国区)", nil];
        } else if (indexPath.row == 1) {
            sheet = [[UIActionSheet alloc] initWithTitle:@"选择歌词源（网易云支持原生双语翻译）"
                                                delegate:self
                                       cancelButtonTitle:@"取消"
                                  destructiveButtonTitle:nil
                                       otherButtonTitles:@"网易云 (双语推荐)", @"酷我", @"酷狗", nil];
        } else {
            sheet = [[UIActionSheet alloc] initWithTitle:@"选择音频码率"
                                                delegate:self
                                       cancelButtonTitle:@"取消"
                                  destructiveButtonTitle:nil
                                       otherButtonTitles:@"128k MP3（省电省流量）", @"320k MP3（高品质）", nil];
        }
        [sheet showInView:self.view];
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0 || indexPath.row == 1) {
            self.activeAlertTag = indexPath.row;
            PMSettings *s = [PMSettings sharedSettings];
            NSString *title = (indexPath.row == 0) ? @"修改主播放桥接 API" : @"修改网易云 API 镜像地址";
            UIAlertView *av = [[UIAlertView alloc] initWithTitle:title
                                                         message:@"输入 http:// 开头的地址"
                                                        delegate:self
                                               cancelButtonTitle:@"取消"
                                               otherButtonTitles:@"保存", nil];
            av.alertViewStyle = UIAlertViewStylePlainTextInput;
            [av textFieldAtIndex:0].text = (indexPath.row == 0) ? s.kuwoBaseURL : s.neteaseBaseURL;
            [av show];
        } else {
            self.activeAlertTag = 2;
            UIAlertView *av = [[UIAlertView alloc] initWithTitle:@"清理离线缓存"
                                                         message:@"将删除已缓存的歌曲 MP3、歌词与封面，确定继续吗？"
                                                        delegate:self
                                               cancelButtonTitle:@"取消"
                                               otherButtonTitles:@"清理", nil];
            [av show];
        }
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    PMSettings *s = [PMSettings sharedSettings];
    if (self.activeSheetTag == 0) {
        s.searchSource = (PMAPISource)buttonIndex;
    } else if (self.activeSheetTag == 1) {
        if (buttonIndex == 0) s.lyricSource = PMAPISourceNetease;
        else if (buttonIndex == 1) s.lyricSource = PMAPISourceKuwo;
        else if (buttonIndex == 2) s.lyricSource = PMAPISourceKugou;
    } else if (self.activeSheetTag == 2) {
        s.artistSource = (PMAPISource)buttonIndex;
    } else if (self.activeSheetTag == 3) {
        s.bitrate = (buttonIndex == 1) ? @"320kmp3" : @"128kmp3";
    }
    [s save];
    [self.tableView reloadData];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) return;
    PMSettings *s = [PMSettings sharedSettings];
    if (self.activeAlertTag == 0) {
        NSString *val = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (val.length > 7) { s.kuwoBaseURL = val; [s save]; }
    } else if (self.activeAlertTag == 1) {
        NSString *val = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (val.length > 7) { s.neteaseBaseURL = val; [s save]; }
    } else if (self.activeAlertTag == 2) {
        [[PMCacheManager sharedManager] clearAllCaches];
    }
    [self.tableView reloadData];
}

@end
