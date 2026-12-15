#import "PMHomeViewController.h"
#import "PMTheme.h"
#import "PMCacheManager.h"
#import "PMPlayerEngine.h"
#import "PMHTTPClient.h"
#import "PMSettingsViewController.h"
#import "PMDetailViewController.h"
#import "PMMusicAPI.h"
#import <QuartzCore/QuartzCore.h>

@interface PMHomeViewController ()
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) CAGradientLayer *topAmbientGradient;
@property (nonatomic, strong) UIView *gridContainer;
@property (nonatomic, strong) UIScrollView *shelfScroll;
@property (nonatomic, strong) NSArray *gridTracks;
@property (nonatomic, strong) NSArray *shelfTracks;
@end

@implementation PMHomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat top = [PMTheme topInset];

    self.scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, top, w, h - top - 104)];
    self.scrollView.backgroundColor = [PMTheme backgroundColor];
    self.scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:self.scrollView];

    // Subtle Cover-Tinted Ambient Top Gradient (Spotify Home signature)
    self.topAmbientGradient = [CAGradientLayer layer];
    self.topAmbientGradient.frame = CGRectMake(0, 0, w, 190);
    [self updateAmbientColor:[PMPlayerEngine sharedEngine].dominantColor];
    [self.scrollView.layer insertSublayer:self.topAmbientGradient atIndex:0];

    // Greeting Header
    UILabel *greet = [[UILabel alloc] initWithFrame:CGRectMake(14, 14, w - 104, 30)];
    greet.backgroundColor = [UIColor clearColor];
    greet.textColor = [PMTheme primaryTextColor];
    greet.font = [UIFont boldSystemFontOfSize:22];
    greet.text = [self timeGreeting];
    [self.scrollView addSubview:greet];

    UIButton *settingsBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    settingsBtn.frame = CGRectMake(w - 44, 12, 34, 34);
    [settingsBtn setImage:[PMTheme icon:PMIconSettings size:22 color:[PMTheme primaryTextColor]] forState:UIControlStateNormal];
    [settingsBtn addTarget:self action:@selector(openSettings) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:settingsBtn];

    // 2-Column Quick-Access Grid (matching IMG_0014.jpg)
    self.gridContainer = [[UIView alloc] initWithFrame:CGRectMake(12, 56, w - 24, 186)];
    self.gridContainer.backgroundColor = [UIColor clearColor];
    [self.scrollView addSubview:self.gridContainer];

    // "猜你喜欢 / 离线精选" Horizontal Shelf
    UILabel *shelfTitle = [[UILabel alloc] initWithFrame:CGRectMake(14, 254, w - 28, 26)];
    shelfTitle.backgroundColor = [UIColor clearColor];
    shelfTitle.textColor = [PMTheme primaryTextColor];
    shelfTitle.font = [UIFont boldSystemFontOfSize:19];
    shelfTitle.text = @"猜你喜欢";
    [self.scrollView addSubview:shelfTitle];

    self.shelfScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 288, w, 176)];
    self.shelfScroll.showsHorizontalScrollIndicator = NO;
    [self.scrollView addSubview:self.shelfScroll];

    self.scrollView.contentSize = CGSizeMake(w, 480);

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshContent) name:PMCacheDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshContent) name:PMPlayerTrackDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onDominantColor:) name:PMPlayerDominantColorDidChangeNotification object:nil];

    [self refreshContent];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSString *)timeGreeting {
    NSDateComponents *comp = [[NSCalendar currentCalendar] components:NSHourCalendarUnit fromDate:[NSDate date]];
    NSInteger hr = comp.hour;
    if (hr < 11) return @"早上好";
    if (hr < 14) return @"中午好";
    if (hr < 18) return @"下午好";
    return @"晚上好";
}

- (void)updateAmbientColor:(UIColor *)color {
    UIColor *c = color ?: [PMTheme defaultCoverTint];
    self.topAmbientGradient.colors = [NSArray arrayWithObjects:
                                      (id)[c colorWithAlphaComponent:0.55f].CGColor,
                                      (id)[PMTheme backgroundColor].CGColor, nil];
}

- (void)onDominantColor:(NSNotification *)note {
    [self updateAmbientColor:note.object];
}

- (void)openSettings {
    PMSettingsViewController *vc = [[PMSettingsViewController alloc] init];
    [self presentModalViewController:vc animated:YES];
}

- (void)refreshContent {
    for (UIView *v in self.gridContainer.subviews) [v removeFromSuperview];
    for (UIView *v in self.shelfScroll.subviews) [v removeFromSuperview];

    NSArray *recent = [[PMCacheManager sharedManager] recentTracks];
    NSArray *favs = [[PMCacheManager sharedManager] favoriteTracks];
    NSArray *cached = [[PMCacheManager sharedManager] allCachedTracks];

    NSMutableArray *grid = [NSMutableArray array];
    for (PMTrack *t in recent) { if (grid.count < 6) [grid addObject:t]; }
    for (PMTrack *t in favs) { if (grid.count < 6 && ![grid containsObject:t]) [grid addObject:t]; }
    self.gridTracks = grid;

    CGFloat gw = self.gridContainer.bounds.size.width;
    CGFloat cardW = floorf((gw - 8.0f) * 0.5f);
    CGFloat cardH = 54.0f;
    NSString *playingKey = [[PMPlayerEngine sharedEngine].currentTrack uniqueKey];

    if (grid.count == 0) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(0, 40, gw, 80)];
        empty.backgroundColor = [PMTheme cardColor];
        empty.layer.cornerRadius = 6;
        empty.clipsToBounds = YES;
        empty.textColor = [PMTheme secondaryTextColor];
        empty.font = [UIFont systemFontOfSize:13];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.numberOfLines = 2;
        empty.text = @"去「搜索」找喜欢的歌曲、歌手或专辑\n播放后将自动出现在这里";
        [self.gridContainer addSubview:empty];
    } else {
        for (NSInteger i = 0; i < (NSInteger)grid.count; i++) {
            PMTrack *t = [grid objectAtIndex:i];
            CGFloat x = (i % 2) * (cardW + 8.0f);
            CGFloat y = (i / 2) * (cardH + 8.0f);

            UIButton *card = [UIButton buttonWithType:UIButtonTypeCustom];
            card.frame = CGRectMake(x, y, cardW, cardH);
            card.backgroundColor = [PMTheme cardColor];
            card.layer.cornerRadius = 4.0f;
            card.clipsToBounds = YES;
            card.tag = i;
            [card addTarget:self action:@selector(tapGridCard:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *img = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, cardH, cardH)];
            img.contentMode = UIViewContentModeScaleAspectFill;
            img.clipsToBounds = YES;
            img.image = [PMTheme placeholderArtworkOfSize:cardH];
            [card addSubview:img];
            [[PMHTTPClient sharedClient] loadImageAtURL:t.coverURL targetSize:110.0f completion:^(UIImage *image) {
                if (image) img.image = image;
            }];

            UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(cardH + 8, 4, cardW - cardH - 14, cardH - 8)];
            lbl.backgroundColor = [UIColor clearColor];
            BOOL isNow = [[t uniqueKey] isEqualToString:playingKey];
            lbl.textColor = isNow ? [PMTheme accentGreen] : [PMTheme primaryTextColor];
            lbl.font = [UIFont boldSystemFontOfSize:12];
            lbl.numberOfLines = 2;
            lbl.text = t.title;
            [card addSubview:lbl];

            [self.gridContainer addSubview:card];
        }
    }

    // Shelf cards: cached + favorites + quick artist discovery
    NSMutableArray *shelf = [NSMutableArray array];
    for (PMTrack *t in cached) { if (shelf.count < 10) [shelf addObject:t]; }
    for (PMTrack *t in favs) { if (shelf.count < 10) [shelf addObject:t]; }
    self.shelfTracks = shelf;

    if (shelf.count == 0) {
        // Show 3 curated starter quick-search chips for instant one-tap demo
        NSArray *starters = [NSArray arrayWithObjects:@"周杰伦", @"陈奕迅", @"宇多田光", @"CAPSULE", nil];
        CGFloat sx = 14.0f;
        for (NSInteger i = 0; i < (NSInteger)starters.count; i++) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(sx, 0, 120, 120);
            b.backgroundColor = [PMTheme cardColor];
            b.layer.cornerRadius = 6;
            b.tag = 100 + i;
            [b setTitle:[starters objectAtIndex:i] forState:UIControlStateNormal];
            [b setTitleColor:[PMTheme primaryTextColor] forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont boldSystemFontOfSize:15];
            [b addTarget:self action:@selector(tapStarterArtist:) forControlEvents:UIControlEventTouchUpInside];
            [self.shelfScroll addSubview:b];
            sx += 132.0f;
        }
        self.shelfScroll.contentSize = CGSizeMake(sx + 8, 176);
    } else {
        CGFloat sx = 14.0f;
        for (NSInteger i = 0; i < (NSInteger)shelf.count; i++) {
            PMTrack *t = [shelf objectAtIndex:i];
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(sx, 0, 124, 168);
            b.tag = i;
            [b addTarget:self action:@selector(tapShelfCard:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *img = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 124, 124)];
            img.backgroundColor = [PMTheme cardColor];
            img.contentMode = UIViewContentModeScaleAspectFill;
            img.clipsToBounds = YES;
            img.image = [PMTheme placeholderArtworkOfSize:124];
            [b addSubview:img];
            [[PMHTTPClient sharedClient] loadImageAtURL:t.coverURL targetSize:200.0f completion:^(UIImage *image) {
                if (image) img.image = image;
            }];

            UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 128, 124, 18)];
            tl.backgroundColor = [UIColor clearColor];
            tl.textColor = [PMTheme primaryTextColor];
            tl.font = [UIFont boldSystemFontOfSize:12];
            tl.text = t.title;
            [b addSubview:tl];

            UILabel *al = [[UILabel alloc] initWithFrame:CGRectMake(0, 146, 124, 16)];
            al.backgroundColor = [UIColor clearColor];
            al.textColor = [PMTheme secondaryTextColor];
            al.font = [UIFont systemFontOfSize:11];
            al.text = t.artist;
            [b addSubview:al];

            [self.shelfScroll addSubview:b];
            sx += 136.0f;
        }
        self.shelfScroll.contentSize = CGSizeMake(sx + 8, 176);
    }
}

- (void)tapGridCard:(UIButton *)btn {
    if (btn.tag < (NSInteger)self.gridTracks.count) {
        [[PMPlayerEngine sharedEngine] playTrack:[self.gridTracks objectAtIndex:btn.tag] inQueue:self.gridTracks];
    }
}

- (void)tapShelfCard:(UIButton *)btn {
    if (btn.tag < (NSInteger)self.shelfTracks.count) {
        [[PMPlayerEngine sharedEngine] playTrack:[self.shelfTracks objectAtIndex:btn.tag] inQueue:self.shelfTracks];
    }
}

- (void)tapStarterArtist:(UIButton *)btn {
    NSString *name = [btn titleForState:UIControlStateNormal];
    PMArtist *a = [[PMArtist alloc] init];
    a.name = name;
    a.source = PMAPISourceKuwo;
    PMDetailViewController *vc = [[PMDetailViewController alloc] initWithArtist:a];
    [self presentModalViewController:vc animated:YES];
}

@end
