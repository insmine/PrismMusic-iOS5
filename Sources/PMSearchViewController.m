#import "PMSearchViewController.h"
#import "PMTheme.h"
#import "PMModels.h"
#import "PMSettings.h"
#import "PMMusicAPI.h"
#import "PMHTTPClient.h"
#import "PMPlayerEngine.h"
#import "PMCacheManager.h"
#import "PMDetailViewController.h"
#import <QuartzCore/QuartzCore.h>

@interface PMSearchViewController ()
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UIButton *sourceBtn;
@property (nonatomic, strong) NSArray *segmentButtons;
@property (nonatomic, assign) NSInteger searchMode; // 0: 单曲, 1: 歌手, 2: 专辑
@property (nonatomic, assign) PMAPISource activeSource;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *results;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation PMSearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];
    self.activeSource = [PMSettings sharedSettings].searchSource;

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat top = [PMTheme topInset];

    // Header Title + Source Switcher
    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectMake(14, top + 10, 120, 28)];
    hdr.backgroundColor = [UIColor clearColor];
    hdr.textColor = [PMTheme primaryTextColor];
    hdr.font = [UIFont boldSystemFontOfSize:22];
    hdr.text = @"搜索";
    [self.view addSubview:hdr];

    self.sourceBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.sourceBtn.frame = CGRectMake(w - 110, top + 11, 96, 26);
    self.sourceBtn.backgroundColor = [PMTheme cardColor];
    self.sourceBtn.layer.cornerRadius = 13;
    self.sourceBtn.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    [self.sourceBtn setTitleColor:[PMTheme accentGreen] forState:UIControlStateNormal];
    [self.sourceBtn addTarget:self action:@selector(pickSource) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.sourceBtn];
    [self updateSourceTitle];

    // Search Input Box
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(14, top + 44, w - 28, 36)];
    box.backgroundColor = [UIColor whiteColor];
    box.layer.cornerRadius = 5;

    self.searchField = [[UITextField alloc] initWithFrame:CGRectMake(10, 0, w - 48, 36)];
    self.searchField.textColor = [UIColor blackColor];
    self.searchField.font = [UIFont systemFontOfSize:14];
    self.searchField.placeholder = @"搜索歌曲、歌手或专辑...";
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.delegate = self;
    [box addSubview:self.searchField];
    [self.view addSubview:box];

    // Segmented Filter Pills (单曲 / 歌手 / 专辑)
    NSArray *titles = [NSArray arrayWithObjects:@"单曲", @"歌手", @"专辑", nil];
    NSMutableArray *btns = [NSMutableArray array];
    CGFloat px = 14.0f;
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(px, top + 88, 66, 26);
        b.layer.cornerRadius = 13;
        b.tag = i;
        b.titleLabel.font = [UIFont boldSystemFontOfSize:12];
        [b setTitle:[titles objectAtIndex:i] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(selectMode:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
        [btns addObject:b];
        px += 74.0f;
    }
    self.segmentButtons = btns;
    [self updateSegmentStyles];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(px + 4, top + 92, w - px - 16, 18)];
    self.statusLabel.backgroundColor = [UIColor clearColor];
    self.statusLabel.textColor = [PMTheme secondaryTextColor];
    self.statusLabel.font = [UIFont systemFontOfSize:11];
    self.statusLabel.textAlignment = NSTextAlignmentRight;
    [self.view addSubview:self.statusLabel];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 122, w, h - top - 226) style:UITableViewStylePlain];
    self.tableView.backgroundColor = [PMTheme backgroundColor];
    self.tableView.separatorColor = [PMTheme dividerColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:self.tableView];
}

- (void)updateSourceTitle {
    [self.sourceBtn setTitle:[NSString stringWithFormat:@"源: %@ ▾", PMAPISourceName(self.activeSource)] forState:UIControlStateNormal];
}

- (void)updateSegmentStyles {
    for (UIButton *b in self.segmentButtons) {
        BOOL sel = (b.tag == self.searchMode);
        b.backgroundColor = sel ? [PMTheme accentGreen] : [PMTheme cardColor];
        [b setTitleColor:(sel ? [UIColor blackColor] : [PMTheme primaryTextColor]) forState:UIControlStateNormal];
    }
}

- (void)pickSource {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"切换搜索数据源"
                                                       delegate:self
                                              cancelButtonTitle:@"取消"
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"酷我 (主播放源)", @"网易云 (推荐)", @"酷狗", @"iTunes (中国区)", nil];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    self.activeSource = (PMAPISource)buttonIndex;
    [self updateSourceTitle];
    if (self.searchField.text.length > 0) [self performSearch];
}

- (void)selectMode:(UIButton *)btn {
    self.searchMode = btn.tag;
    [self updateSegmentStyles];
    if (self.searchField.text.length > 0) [self performSearch];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [self performSearch];
    return YES;
}

- (void)performSearch {
    NSString *kw = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (kw.length == 0) return;
    self.statusLabel.text = @"查询中...";

    if (self.searchMode == 0) {
        [[PMMusicAPI sharedAPI] searchTracks:kw page:1 source:self.activeSource completion:^(NSArray *tracks, NSError *error) {
            self.results = tracks;
            self.statusLabel.text = [NSString stringWithFormat:@"%lu 首结果", (unsigned long)tracks.count];
            [self.tableView reloadData];
        }];
    } else if (self.searchMode == 1) {
        [[PMMusicAPI sharedAPI] searchArtists:kw page:1 source:self.activeSource completion:^(NSArray *artists, NSError *error) {
            self.results = artists;
            self.statusLabel.text = [NSString stringWithFormat:@"%lu 位歌手", (unsigned long)artists.count];
            [self.tableView reloadData];
        }];
    } else {
        [[PMMusicAPI sharedAPI] searchAlbums:kw page:1 source:self.activeSource completion:^(NSArray *albums, NSError *error) {
            self.results = albums;
            self.statusLabel.text = [NSString stringWithFormat:@"%lu 张专辑", (unsigned long)albums.count];
            [self.tableView reloadData];
        }];
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.results.count; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 58.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PMSearchCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [PMTheme backgroundColor];
        cell.contentView.backgroundColor = [PMTheme backgroundColor];
        cell.contentView.opaque = YES;
        cell.textLabel.textColor = [PMTheme primaryTextColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
        cell.detailTextLabel.textColor = [PMTheme secondaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
        cell.selectionStyle = UITableViewCellSelectionStyleGray;
    }

    id item = [self.results objectAtIndex:indexPath.row];
    cell.imageView.image = [PMTheme placeholderArtworkOfSize:44];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if ([item isKindOfClass:[PMTrack class]]) {
        PMTrack *t = (PMTrack *)item;
        BOOL cached = [[PMCacheManager sharedManager] isTrackCached:t];
        cell.textLabel.text = t.title;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@%@%@",
                                     t.artist,
                                     t.album.length > 0 ? [NSString stringWithFormat:@" · %@", t.album] : @"",
                                     cached ? @" · 已缓存" : @""];
        if (t.coverURL.length > 0) {
            [[PMHTTPClient sharedClient] loadImageAtURL:t.coverURL targetSize:88.0f completion:^(UIImage *image) {
                UITableViewCell *visible = [tableView cellForRowAtIndexPath:indexPath];
                if (visible && image) { visible.imageView.image = image; [visible setNeedsLayout]; }
            }];
        }
    } else if ([item isKindOfClass:[PMArtist class]]) {
        PMArtist *a = (PMArtist *)item;
        cell.textLabel.text = a.name;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"歌手 · %@ 作品主页", PMAPISourceName(a.source)];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (a.avatarURL.length > 0) {
            [[PMHTTPClient sharedClient] loadImageAtURL:a.avatarURL targetSize:88.0f completion:^(UIImage *image) {
                UITableViewCell *visible = [tableView cellForRowAtIndexPath:indexPath];
                if (visible && image) { visible.imageView.image = image; [visible setNeedsLayout]; }
            }];
        }
    } else if ([item isKindOfClass:[PMAlbum class]]) {
        PMAlbum *al = (PMAlbum *)item;
        cell.textLabel.text = al.title;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"专辑 · %@", al.artist ?: @""];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (al.coverURL.length > 0) {
            [[PMHTTPClient sharedClient] loadImageAtURL:al.coverURL targetSize:88.0f completion:^(UIImage *image) {
                UITableViewCell *visible = [tableView cellForRowAtIndexPath:indexPath];
                if (visible && image) { visible.imageView.image = image; [visible setNeedsLayout]; }
            }];
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self.searchField resignFirstResponder];
    id item = [self.results objectAtIndex:indexPath.row];
    if ([item isKindOfClass:[PMTrack class]]) {
        [[PMPlayerEngine sharedEngine] playTrack:(PMTrack *)item inQueue:self.results];
    } else if ([item isKindOfClass:[PMArtist class]]) {
        PMDetailViewController *vc = [[PMDetailViewController alloc] initWithArtist:(PMArtist *)item];
        [self presentModalViewController:vc animated:YES];
    } else if ([item isKindOfClass:[PMAlbum class]]) {
        PMDetailViewController *vc = [[PMDetailViewController alloc] initWithAlbum:(PMAlbum *)item];
        [self presentModalViewController:vc animated:YES];
    }
}

@end
