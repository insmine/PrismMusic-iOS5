#import "PMAppDelegate.h"
#import "PMTheme.h"
#import "PMPlayerEngine.h"
#import "PMHTTPClient.h"
#import "PMHomeViewController.h"
#import "PMSearchViewController.h"
#import "PMLibraryViewController.h"
#import "PMNowPlayingViewController.h"
#import <QuartzCore/QuartzCore.h>

@interface PMRootShellViewController : UIViewController
@property (nonatomic, strong) NSArray *tabs;
@property (nonatomic, strong) NSArray *tabButtons;
@property (nonatomic, assign) NSInteger selectedIndex;
@property (nonatomic, strong) UIView *contentContainer;
@property (nonatomic, strong) UIView *miniPlayerBar;
@property (nonatomic, strong) UIImageView *miniCover;
@property (nonatomic, strong) UILabel *miniTitle;
@property (nonatomic, strong) UILabel *miniArtist;
@property (nonatomic, strong) UIButton *miniPlayBtn;
@property (nonatomic, strong) UIView *miniProgressFill;
@end

@implementation PMRootShellViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    self.contentContainer = [[UIView alloc] initWithFrame:self.view.bounds];
    self.contentContainer.backgroundColor = [PMTheme backgroundColor];
    [self.view addSubview:self.contentContainer];

    PMHomeViewController *home = [[PMHomeViewController alloc] init];
    PMSearchViewController *search = [[PMSearchViewController alloc] init];
    PMLibraryViewController *lib = [[PMLibraryViewController alloc] init];
    self.tabs = [NSArray arrayWithObjects:home, search, lib, nil];

    // Persistent Spotify Mini-Player Bar (52pt height, sits directly above 52pt tab bar)
    self.miniPlayerBar = [[UIView alloc] initWithFrame:CGRectMake(0, h - 104, w, 52)];
    self.miniPlayerBar.backgroundColor = [PMTheme miniPlayerColor];

    UIView *progBg = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 2)];
    progBg.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.12f];
    [self.miniPlayerBar addSubview:progBg];

    self.miniProgressFill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 2)];
    self.miniProgressFill.backgroundColor = [PMTheme accentGreen];
    [self.miniPlayerBar addSubview:self.miniProgressFill];

    self.miniCover = [[UIImageView alloc] initWithFrame:CGRectMake(0, 2, 50, 50)];
    self.miniCover.backgroundColor = [PMTheme cardColor];
    self.miniCover.contentMode = UIViewContentModeScaleAspectFill;
    self.miniCover.clipsToBounds = YES;
    self.miniCover.image = [PMTheme placeholderArtworkOfSize:50];
    [self.miniPlayerBar addSubview:self.miniCover];

    UIButton *openPlayerBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    openPlayerBtn.frame = CGRectMake(50, 2, w - 104, 50);
    [openPlayerBtn addTarget:self action:@selector(openNowPlaying) forControlEvents:UIControlEventTouchUpInside];
    [self.miniPlayerBar addSubview:openPlayerBtn];

    self.miniTitle = [[UILabel alloc] initWithFrame:CGRectMake(60, 8, w - 118, 18)];
    self.miniTitle.backgroundColor = [UIColor clearColor];
    self.miniTitle.textColor = [PMTheme primaryTextColor];
    self.miniTitle.font = [UIFont boldSystemFontOfSize:13];
    self.miniTitle.text = @"PrismMusic";
    [self.miniPlayerBar addSubview:self.miniTitle];

    self.miniArtist = [[UILabel alloc] initWithFrame:CGRectMake(60, 27, w - 118, 16)];
    self.miniArtist.backgroundColor = [UIColor clearColor];
    self.miniArtist.textColor = [PMTheme secondaryTextColor];
    self.miniArtist.font = [UIFont systemFontOfSize:11];
    self.miniArtist.text = @"搜索并播放音乐";
    [self.miniPlayerBar addSubview:self.miniArtist];

    self.miniPlayBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.miniPlayBtn.frame = CGRectMake(w - 48, 6, 42, 42);
    [self.miniPlayBtn setImage:[PMTheme icon:PMIconPlay size:22 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.miniPlayBtn addTarget:self action:@selector(togglePlay) forControlEvents:UIControlEventTouchUpInside];
    [self.miniPlayerBar addSubview:self.miniPlayBtn];

    [self.view addSubview:self.miniPlayerBar];

    // Custom Flat Dark Spotify Tab Bar (zero iOS 5 glossy chrome overhead!)
    UIView *tabBar = [[UIView alloc] initWithFrame:CGRectMake(0, h - 52, w, 52)];
    tabBar.backgroundColor = [PMTheme surfaceColor];
    UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 1)];
    topLine.backgroundColor = [PMTheme dividerColor];
    [tabBar addSubview:topLine];

    NSArray *labels = [NSArray arrayWithObjects:@"主页", @"搜索", @"音乐库", nil];
    PMIconType icons[3] = { PMIconHome, PMIconSearch, PMIconLibrary };
    NSMutableArray *tBtns = [NSMutableArray array];
    CGFloat tw = w / 3.0f;
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(i * tw, 1, tw, 51);
        b.tag = i;
        [b addTarget:self action:@selector(tapTab:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake((tw - 22) * 0.5f, 7, 22, 22)];
        iv.tag = 10;
        iv.image = [PMTheme icon:icons[i] size:22 color:[PMTheme secondaryTextColor]];
        [b addSubview:iv];

        UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 32, tw, 14)];
        tl.tag = 11;
        tl.backgroundColor = [UIColor clearColor];
        tl.textAlignment = NSTextAlignmentCenter;
        tl.font = [UIFont systemFontOfSize:10];
        tl.text = [labels objectAtIndex:i];
        tl.textColor = [PMTheme secondaryTextColor];
        [b addSubview:tl];

        [tabBar addSubview:b];
        [tBtns addObject:b];
    }
    self.tabButtons = tBtns;
    [self.view addSubview:tabBar];

    [self switchToTab:0];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(syncMiniPlayer) name:PMPlayerTrackDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(syncMiniPlayer) name:PMPlayerStateDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(syncMiniPlayer) name:PMPlayerDominantColorDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(syncMiniProgress) name:PMPlayerProgressDidChangeNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)tapTab:(UIButton *)btn { [self switchToTab:btn.tag]; }

- (void)switchToTab:(NSInteger)index {
    self.selectedIndex = index;
    for (UIView *sub in self.contentContainer.subviews) [sub removeFromSuperview];
    UIViewController *vc = [self.tabs objectAtIndex:index];
    vc.view.frame = self.contentContainer.bounds;
    [self.contentContainer addSubview:vc.view];

    PMIconType icons[3] = { PMIconHome, PMIconSearch, PMIconLibrary };
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [self.tabButtons objectAtIndex:i];
        BOOL active = (i == index);
        UIColor *col = active ? [UIColor whiteColor] : [PMTheme secondaryTextColor];
        UIImageView *iv = (UIImageView *)[b viewWithTag:10];
        UILabel *tl = (UILabel *)[b viewWithTag:11];
        iv.image = [PMTheme icon:icons[i] size:22 color:col];
        tl.textColor = col;
    }
}

- (void)syncMiniPlayer {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    PMTrack *t = eng.currentTrack;
    if (t) {
        self.miniTitle.text = t.title;
        self.miniArtist.text = eng.isLoading ? @"正在桥接音源..." : (t.artist ?: @"");
    }
    self.miniCover.image = eng.currentArtwork ?: [PMTheme placeholderArtworkOfSize:50];
    [self.miniPlayBtn setImage:[PMTheme icon:(eng.isPlaying ? PMIconPause : PMIconPlay) size:22 color:[UIColor whiteColor]]
                      forState:UIControlStateNormal];
}

- (void)syncMiniProgress {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    if (eng.duration > 0) {
        CGFloat ratio = (CGFloat)(eng.currentTime / eng.duration);
        ratio = fmaxf(0.0f, fminf(1.0f, ratio));
        self.miniProgressFill.frame = CGRectMake(0, 0, self.miniPlayerBar.bounds.size.width * ratio, 2);
    }
}

- (void)togglePlay { [[PMPlayerEngine sharedEngine] togglePlayPause]; }

- (void)openNowPlaying {
    PMNowPlayingViewController *np = [[PMNowPlayingViewController alloc] init];
    [self presentModalViewController:np animated:YES];
}

- (BOOL)canBecomeFirstResponder { return YES; }

- (void)remoteControlReceivedWithEvent:(UIEvent *)event {
    if (event.type != UIEventTypeRemoteControl) return;
    switch (event.subtype) {
        case UIEventSubtypeRemoteControlPlay: [[PMPlayerEngine sharedEngine] resume]; break;
        case UIEventSubtypeRemoteControlPause: [[PMPlayerEngine sharedEngine] pause]; break;
        case UIEventSubtypeRemoteControlTogglePlayPause: [[PMPlayerEngine sharedEngine] togglePlayPause]; break;
        case UIEventSubtypeRemoteControlNextTrack: [[PMPlayerEngine sharedEngine] playNext]; break;
        case UIEventSubtypeRemoteControlPreviousTrack: [[PMPlayerEngine sharedEngine] playPrevious]; break;
        default: break;
    }
}

@end

@implementation PMAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    // Dark status bar on iOS 5/6 & light content on iOS 7+
    [application setStatusBarStyle:UIStatusBarStyleBlackOpaque animated:NO];

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [PMTheme backgroundColor];

    PMRootShellViewController *root = [[PMRootShellViewController alloc] init];
    self.window.rootViewController = root;
    [self.window makeKeyAndVisible];

    [application beginReceivingRemoteControlEvents];
    [root becomeFirstResponder];
    return YES;
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[PMPlayerEngine sharedEngine] applicationDidEnterBackground];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
    [[PMPlayerEngine sharedEngine] applicationWillEnterForeground];
}

- (void)applicationDidReceiveMemoryWarning:(UIApplication *)application {
    // Immediately free RAM image cache on 256MB/512MB legacy devices to avoid Jetsam
    [[PMHTTPClient sharedClient] clearMemoryImageCache];
}

@end
