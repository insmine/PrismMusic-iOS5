#import "PMLibraryViewController.h"
#import "PMTheme.h"
#import "PMCacheManager.h"
#import "PMPlayerEngine.h"
#import <QuartzCore/QuartzCore.h>

@interface PMLibraryViewController ()
@property (nonatomic, assign) NSInteger activeTab; // 0: 已缓存, 1: 我喜欢, 2: 最近播放
@property (nonatomic, strong) NSArray *tabButtons;
@property (nonatomic, strong) UILabel *sizeLabel;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *items;
@end

@implementation PMLibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat top = [PMTheme topInset];

    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectMake(14, top + 10, 140, 28)];
    hdr.backgroundColor = [UIColor clearColor];
    hdr.textColor = [PMTheme primaryTextColor];
    hdr.font = [UIFont boldSystemFontOfSize:22];
    hdr.text = @"音乐库";
    [self.view addSubview:hdr];

    self.sizeLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 134, top + 15, 120, 18)];
    self.sizeLabel.backgroundColor = [UIColor clearColor];
    self.sizeLabel.textColor = [PMTheme secondaryTextColor];
    self.sizeLabel.font = [UIFont systemFontOfSize:12];
    self.sizeLabel.textAlignment = NSTextAlignmentRight;
    [self.view addSubview:self.sizeLabel];

    NSArray *titles = [NSArray arrayWithObjects:@"已缓存", @"我喜欢", @"最近播放", nil];
    NSMutableArray *btns = [NSMutableArray array];
    CGFloat px = 14.0f;
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(px, top + 46, 76, 28);
        b.layer.cornerRadius = 14;
        b.tag = i;
        b.titleLabel.font = [UIFont boldSystemFontOfSize:12];
        [b setTitle:[titles objectAtIndex:i] forState:UIControlStateNormal];
        [b addTarget:self action:@selector(selectTab:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
        [btns addObject:b];
        px += 84.0f;
    }
    self.tabButtons = btns;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 84, w, h - top - 188) style:UITableViewStylePlain];
    self.tableView.backgroundColor = [PMTheme backgroundColor];
    self.tableView.separatorColor = [PMTheme dividerColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:self.tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:PMCacheDidUpdateNotification object:nil];
    [self reloadData];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)selectTab:(UIButton *)btn {
    self.activeTab = btn.tag;
    [self reloadData];
}

- (void)reloadData {
    for (UIButton *b in self.tabButtons) {
        BOOL sel = (b.tag == self.activeTab);
        b.backgroundColor = sel ? [PMTheme accentGreen] : [PMTheme cardColor];
        [b setTitleColor:(sel ? [UIColor blackColor] : [PMTheme primaryTextColor]) forState:UIControlStateNormal];
    }
    PMCacheManager *cm = [PMCacheManager sharedManager];
    self.sizeLabel.text = [NSString stringWithFormat:@"缓存: %@", [cm formattedCacheSize]];
    if (self.activeTab == 0) self.items = [cm allCachedTracks];
    else if (self.activeTab == 1) self.items = [cm favoriteTracks];
    else self.items = [cm recentTracks];
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.items.count; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 56.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PMLibCell";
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
    PMTrack *t = [self.items objectAtIndex:indexPath.row];
    BOOL cached = [[PMCacheManager sharedManager] isTrackCached:t];
    cell.textLabel.text = t.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@%@", t.artist ?: @"", cached ? @" · 离线可用" : @""];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    PMTrack *t = [self.items objectAtIndex:indexPath.row];
    [[PMPlayerEngine sharedEngine] playTrack:t inQueue:self.items];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return (self.activeTab == 0);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && self.activeTab == 0) {
        PMTrack *t = [self.items objectAtIndex:indexPath.row];
        [[PMCacheManager sharedManager] removeCachedTrack:t];
    }
}

@end
