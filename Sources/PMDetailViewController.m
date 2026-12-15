#import "PMDetailViewController.h"
#import "PMTheme.h"
#import "PMMusicAPI.h"
#import "PMHTTPClient.h"
#import "PMPlayerEngine.h"
#import "PMCacheManager.h"
#import <QuartzCore/QuartzCore.h>

@interface PMDetailViewController ()
@property (nonatomic, strong) PMArtist *artist;
@property (nonatomic, strong) PMAlbum *album;
@property (nonatomic, strong) NSArray *tracks;
@property (nonatomic, strong) NSArray *albums;
@property (nonatomic, assign) NSInteger activeTab; // 0: 热门单曲, 1: 专辑
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIImageView *heroImageView;
@property (nonatomic, strong) CAGradientLayer *heroGradient;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *tabTracksBtn;
@property (nonatomic, strong) UIButton *tabAlbumsBtn;
@end

@implementation PMDetailViewController

- (id)initWithArtist:(PMArtist *)artist {
    self = [super init];
    if (self) { _artist = artist; }
    return self;
}

- (id)initWithAlbum:(PMAlbum *)album {
    self = [super init];
    if (self) { _album = album; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];

    CGFloat top = [PMTheme topInset];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, top, w, h - top) style:UITableViewStylePlain];
    self.tableView.backgroundColor = [PMTheme backgroundColor];
    self.tableView.separatorColor = [PMTheme dividerColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.tableHeaderView = [self buildHeaderView:w];
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 120)];
    [self.view addSubview:self.tableView];

    [self loadData];
}

- (UIView *)buildHeaderView:(CGFloat)w {
    BOOL isArtist = (self.artist != nil);
    CGFloat hdrH = isArtist ? 215.0f : 185.0f;
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, hdrH)];
    hdr.backgroundColor = [PMTheme backgroundColor];

    self.heroGradient = [CAGradientLayer layer];
    self.heroGradient.frame = hdr.bounds;
    self.heroGradient.colors = [NSArray arrayWithObjects:
                                (id)[PMTheme defaultCoverTint].CGColor,
                                (id)[PMTheme backgroundColor].CGColor, nil];
    [hdr.layer insertSublayer:self.heroGradient atIndex:0];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    backBtn.frame = CGRectMake(8, 8, 34, 34);
    [backBtn setImage:[PMTheme icon:PMIconBack size:22 color:[PMTheme primaryTextColor]] forState:UIControlStateNormal];
    [backBtn addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [hdr addSubview:backBtn];

    UILabel *srcBadge = [[UILabel alloc] initWithFrame:CGRectMake(w - 92, 14, 80, 20)];
    srcBadge.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35f];
    srcBadge.textColor = [PMTheme secondaryTextColor];
    srcBadge.font = [UIFont boldSystemFontOfSize:11];
    srcBadge.textAlignment = NSTextAlignmentCenter;
    srcBadge.layer.cornerRadius = 10;
    srcBadge.clipsToBounds = YES;
    PMAPISource src = isArtist ? self.artist.source : self.album.source;
    srcBadge.text = [NSString stringWithFormat:@"%@ 源", PMAPISourceName(src)];
    [hdr addSubview:srcBadge];

    self.heroImageView = [[UIImageView alloc] initWithFrame:CGRectMake(16, 48, 86, 86)];
    self.heroImageView.backgroundColor = [PMTheme cardColor];
    self.heroImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.heroImageView.clipsToBounds = YES;
    self.heroImageView.layer.cornerRadius = isArtist ? 43.0f : 6.0f;
    self.heroImageView.image = [PMTheme placeholderArtworkOfSize:86];
    [hdr addSubview:self.heroImageView];

    UILabel *nameLbl = [[UILabel alloc] initWithFrame:CGRectMake(114, 52, w - 128, 44)];
    nameLbl.backgroundColor = [UIColor clearColor];
    nameLbl.textColor = [PMTheme primaryTextColor];
    nameLbl.font = [UIFont boldSystemFontOfSize:18];
    nameLbl.numberOfLines = 2;
    nameLbl.text = isArtist ? self.artist.name : self.album.title;
    [hdr addSubview:nameLbl];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(114, 98, w - 128, 18)];
    self.statusLabel.backgroundColor = [UIColor clearColor];
    self.statusLabel.textColor = [PMTheme secondaryTextColor];
    self.statusLabel.font = [UIFont systemFontOfSize:12];
    self.statusLabel.text = isArtist ? @"正在加载歌手作品..." : (self.album.artist ?: @"正在加载专辑...");
    [hdr addSubview:self.statusLabel];

    UIButton *playAllBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    playAllBtn.frame = CGRectMake(16, 144, 118, 32);
    playAllBtn.backgroundColor = [PMTheme accentGreen];
    playAllBtn.layer.cornerRadius = 16;
    [playAllBtn setTitle:@"▶ 播放全部" forState:UIControlStateNormal];
    [playAllBtn setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    playAllBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    [playAllBtn addTarget:self action:@selector(playAll) forControlEvents:UIControlEventTouchUpInside];
    [hdr addSubview:playAllBtn];

    if (isArtist) {
        self.tabTracksBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        self.tabTracksBtn.frame = CGRectMake(16, 184, 82, 26);
        [self.tabTracksBtn setTitle:@"热门单曲" forState:UIControlStateNormal];
        self.tabTracksBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        [self.tabTracksBtn addTarget:self action:@selector(selectTracksTab) forControlEvents:UIControlEventTouchUpInside];
        [hdr addSubview:self.tabTracksBtn];

        self.tabAlbumsBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        self.tabAlbumsBtn.frame = CGRectMake(106, 184, 72, 26);
        [self.tabAlbumsBtn setTitle:@"专辑" forState:UIControlStateNormal];
        self.tabAlbumsBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
        [self.tabAlbumsBtn addTarget:self action:@selector(selectAlbumsTab) forControlEvents:UIControlEventTouchUpInside];
        [hdr addSubview:self.tabAlbumsBtn];
        [self updateTabStyles];
    }

    NSString *imgURL = isArtist ? self.artist.avatarURL : self.album.coverURL;
    [self loadHeroImage:imgURL];
    return hdr;
}

- (void)loadHeroImage:(NSString *)url {
    if (!url.length) return;
    [[PMHTTPClient sharedClient] loadImageAtURL:url targetSize:180.0f completion:^(UIImage *image) {
        if (!image) return;
        self.heroImageView.image = image;
        UIColor *dom = [PMTheme dominantColorFromImage:image];
        self.heroGradient.colors = [NSArray arrayWithObjects:(id)dom.CGColor, (id)[PMTheme backgroundColor].CGColor, nil];
    }];
}

- (void)updateTabStyles {
    [self.tabTracksBtn setTitleColor:(self.activeTab == 0 ? [PMTheme accentGreen] : [PMTheme secondaryTextColor]) forState:UIControlStateNormal];
    [self.tabAlbumsBtn setTitleColor:(self.activeTab == 1 ? [PMTheme accentGreen] : [PMTheme secondaryTextColor]) forState:UIControlStateNormal];
}

- (void)selectTracksTab { self.activeTab = 0; [self updateTabStyles]; [self.tableView reloadData]; }
- (void)selectAlbumsTab { self.activeTab = 1; [self updateTabStyles]; [self.tableView reloadData]; }

- (void)goBack {
    if (self.navigationController) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissModalViewControllerAnimated:YES];
    }
}

- (void)playAll {
    if (self.tracks.count > 0) {
        [[PMPlayerEngine sharedEngine] playTrack:[self.tracks objectAtIndex:0] inQueue:self.tracks];
    }
}

- (void)loadData {
    if (self.artist) {
        [[PMMusicAPI sharedAPI] fetchArtistWorks:self.artist completion:^(PMArtist *updated, NSArray *topTracks, NSArray *albums, NSError *error) {
            self.tracks = topTracks;
            self.albums = albums;
            if (updated.avatarURL.length > 0) [self loadHeroImage:updated.avatarURL];
            self.statusLabel.text = [NSString stringWithFormat:@"%lu 首热门 · %lu 张专辑",
                                     (unsigned long)topTracks.count, (unsigned long)albums.count];
            [self.tableView reloadData];
        }];
    } else if (self.album) {
        [[PMMusicAPI sharedAPI] fetchAlbumTracks:self.album completion:^(NSArray *tracks, NSError *error) {
            self.tracks = tracks;
            self.statusLabel.text = [NSString stringWithFormat:@"%@ · %lu 首曲目",
                                     self.album.artist ?: @"", (unsigned long)tracks.count];
            [self.tableView reloadData];
        }];
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.artist && self.activeTab == 1) return self.albums.count;
    return self.tracks.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 56.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PMDetailCell";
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

    if (self.artist && self.activeTab == 1) {
        PMAlbum *al = [self.albums objectAtIndex:indexPath.row];
        cell.textLabel.text = al.title;
        cell.detailTextLabel.text = al.publishDate.length > 0 ? al.publishDate : al.artist;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        PMTrack *t = [self.tracks objectAtIndex:indexPath.row];
        BOOL cached = [[PMCacheManager sharedManager] isTrackCached:t];
        cell.textLabel.text = [NSString stringWithFormat:@"%ld. %@", (long)(indexPath.row + 1), t.title];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@%@%@",
                                     t.album.length > 0 ? t.album : t.artist,
                                     cached ? @" · 已缓存" : @"",
                                     t.duration > 0 ? [NSString stringWithFormat:@" · %@", [PMTheme formatTime:t.duration]] : @""];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.artist && self.activeTab == 1) {
        PMAlbum *al = [self.albums objectAtIndex:indexPath.row];
        PMDetailViewController *vc = [[PMDetailViewController alloc] initWithAlbum:al];
        if (self.navigationController) [self.navigationController pushViewController:vc animated:YES];
        else [self presentModalViewController:vc animated:YES];
    } else {
        PMTrack *t = [self.tracks objectAtIndex:indexPath.row];
        [[PMPlayerEngine sharedEngine] playTrack:t inQueue:self.tracks];
    }
}

@end
