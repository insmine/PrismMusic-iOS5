#import "PMNowPlayingViewController.h"
#import "PMPlayerEngine.h"
#import "PMTheme.h"
#import "PMCacheManager.h"
#import "PMMusicAPI.h"
#import "PMSettings.h"
#import "PMDetailViewController.h"
#import <QuartzCore/QuartzCore.h>

@interface PMNowPlayingViewController ()
@property (nonatomic, strong) CAGradientLayer *bgGradient;
@property (nonatomic, strong) UILabel *contextLabel;
@property (nonatomic, strong) UIImageView *coverImageView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *artistButton;
@property (nonatomic, strong) UISlider *progressSlider;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) UIButton *heartBtn;
@property (nonatomic, strong) UIButton *playPauseBtn;
@property (nonatomic, strong) UIButton *cacheBtn;
@property (nonatomic, strong) UIButton *lyricsPeekCard;
@property (nonatomic, strong) UILabel *lyricsPeekPreview;
@property (nonatomic, assign) BOOL isSeeking;

// Expanded Lyrics Overlay
@property (nonatomic, strong) UIView *lyricsOverlay;
@property (nonatomic, strong) UITableView *lyricsTable;
@property (nonatomic, strong) UIButton *transToggleBtn;
@property (nonatomic, assign) NSInteger activeLyricIndex;
@end

@implementation PMNowPlayingViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [PMTheme backgroundColor];
    self.activeLyricIndex = -1;

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat top = [PMTheme topInset];
    BOOL compact = [PMTheme isCompactScreen]; // iPhone 4 (320x480)

    // Dynamic Cover-Color Gradient Background
    self.bgGradient = [CAGradientLayer layer];
    self.bgGradient.frame = self.view.bounds;
    self.bgGradient.locations = [NSArray arrayWithObjects:[NSNumber numberWithFloat:0.0f], [NSNumber numberWithFloat:0.85f], nil];
    [self.view.layer insertSublayer:self.bgGradient atIndex:0];

    // Top Bar
    UIButton *downBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    downBtn.frame = CGRectMake(10, top + 6, 36, 36);
    [downBtn setImage:[PMTheme icon:PMIconChevronDown size:22 color:[PMTheme primaryTextColor]] forState:UIControlStateNormal];
    [downBtn addTarget:self action:@selector(dismissSelf) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:downBtn];

    self.contextLabel = [[UILabel alloc] initWithFrame:CGRectMake(50, top + 12, w - 100, 22)];
    self.contextLabel.backgroundColor = [UIColor clearColor];
    self.contextLabel.textColor = [PMTheme primaryTextColor];
    self.contextLabel.font = [UIFont boldSystemFontOfSize:13];
    self.contextLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.contextLabel];

    UIButton *moreBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    moreBtn.frame = CGRectMake(w - 46, top + 6, 36, 36);
    [moreBtn setImage:[PMTheme icon:PMIconMore size:22 color:[PMTheme primaryTextColor]] forState:UIControlStateNormal];
    [moreBtn addTarget:self action:@selector(showMoreMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:moreBtn];

    // Square Album Cover (responsive: 204px on iPhone 4, 256px on iPhone 5)
    CGFloat coverDim = compact ? 204.0f : 256.0f;
    CGFloat coverY = top + (compact ? 44.0f : 56.0f);
    self.coverImageView = [[UIImageView alloc] initWithFrame:CGRectMake((w - coverDim) * 0.5f, coverY, coverDim, coverDim)];
    self.coverImageView.backgroundColor = [PMTheme cardColor];
    self.coverImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.coverImageView.clipsToBounds = YES;
    self.coverImageView.layer.cornerRadius = 4.0f;
    [self.view addSubview:self.coverImageView];

    // Track Title & Tappable Artist
    CGFloat metaY = CGRectGetMaxY(self.coverImageView.frame) + (compact ? 12.0f : 20.0f);
    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, metaY, w - 48, 24)];
    self.titleLabel.backgroundColor = [UIColor clearColor];
    self.titleLabel.textColor = [PMTheme primaryTextColor];
    self.titleLabel.font = [UIFont boldSystemFontOfSize:compact ? 18 : 20];
    [self.view addSubview:self.titleLabel];

    self.artistButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.artistButton.frame = CGRectMake(24, metaY + 24, w - 48, 22);
    self.artistButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.artistButton setTitleColor:[UIColor colorWithWhite:0.82f alpha:1.0f] forState:UIControlStateNormal];
    self.artistButton.titleLabel.font = [UIFont systemFontOfSize:14];
    [self.artistButton addTarget:self action:@selector(openArtistPage) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.artistButton];

    // Slim Spotify Progress Slider
    CGFloat sliderY = metaY + (compact ? 50.0f : 58.0f);
    self.progressSlider = [[UISlider alloc] initWithFrame:CGRectMake(22, sliderY, w - 44, 24)];
    if ([self.progressSlider respondsToSelector:@selector(setMinimumTrackTintColor:)]) {
        self.progressSlider.minimumTrackTintColor = [UIColor whiteColor];
        self.progressSlider.maximumTrackTintColor = [UIColor colorWithWhite:1.0f alpha:0.25f];
    }
    [self.progressSlider addTarget:self action:@selector(sliderTouchDown) forControlEvents:UIControlEventTouchDown];
    [self.progressSlider addTarget:self action:@selector(sliderTouchUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [self.view addSubview:self.progressSlider];

    self.elapsedLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, sliderY + 22, 60, 14)];
    self.elapsedLabel.backgroundColor = [UIColor clearColor];
    self.elapsedLabel.textColor = [UIColor colorWithWhite:0.75f alpha:1.0f];
    self.elapsedLabel.font = [UIFont systemFontOfSize:11];
    [self.view addSubview:self.elapsedLabel];

    self.remainingLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 84, sliderY + 22, 60, 14)];
    self.remainingLabel.backgroundColor = [UIColor clearColor];
    self.remainingLabel.textColor = [UIColor colorWithWhite:0.75f alpha:1.0f];
    self.remainingLabel.font = [UIFont systemFontOfSize:11];
    self.remainingLabel.textAlignment = NSTextAlignmentRight;
    [self.view addSubview:self.remainingLabel];

    // Transport Controls Row (Heart | Prev | Big White Play/Pause | Next | Cache)
    CGFloat ctrlY = sliderY + (compact ? 40.0f : 48.0f);
    CGFloat playSize = compact ? 54.0f : 62.0f;

    self.heartBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.heartBtn.frame = CGRectMake(22, ctrlY + (playSize - 34) * 0.5f, 34, 34);
    [self.heartBtn addTarget:self action:@selector(toggleHeart) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.heartBtn];

    UIButton *prevBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    prevBtn.frame = CGRectMake(w * 0.5f - playSize * 0.5f - 54, ctrlY + (playSize - 38) * 0.5f, 38, 38);
    [prevBtn setImage:[PMTheme icon:PMIconPrev size:26 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [prevBtn addTarget:self action:@selector(tapPrev) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:prevBtn];

    self.playPauseBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.playPauseBtn.frame = CGRectMake((w - playSize) * 0.5f, ctrlY, playSize, playSize);
    self.playPauseBtn.backgroundColor = [UIColor whiteColor];
    self.playPauseBtn.layer.cornerRadius = playSize * 0.5f;
    [self.playPauseBtn addTarget:self action:@selector(tapPlayPause) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playPauseBtn];

    UIButton *nextBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    nextBtn.frame = CGRectMake(w * 0.5f + playSize * 0.5f + 16, ctrlY + (playSize - 38) * 0.5f, 38, 38);
    [nextBtn setImage:[PMTheme icon:PMIconNext size:26 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [nextBtn addTarget:self action:@selector(tapNext) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:nextBtn];

    self.cacheBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.cacheBtn.frame = CGRectMake(w - 56, ctrlY + (playSize - 34) * 0.5f, 34, 34);
    [self.cacheBtn addTarget:self action:@selector(tapCache) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.cacheBtn];

    // Spotify Bottom "歌词" Peek Card
    CGFloat cardY = h - (compact ? 42.0f : 56.0f);
    self.lyricsPeekCard = [UIButton buttonWithType:UIButtonTypeCustom];
    self.lyricsPeekCard.frame = CGRectMake(14, cardY, w - 28, h - cardY + 8);
    self.lyricsPeekCard.backgroundColor = [UIColor colorWithWhite:0.25f alpha:0.65f];
    self.lyricsPeekCard.layer.cornerRadius = 10.0f;
    [self.lyricsPeekCard addTarget:self action:@selector(openLyricsOverlay) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.lyricsPeekCard];

    UILabel *lrcHdr = [[UILabel alloc] initWithFrame:CGRectMake(14, 8, 60, 18)];
    lrcHdr.backgroundColor = [UIColor clearColor];
    lrcHdr.textColor = [UIColor whiteColor];
    lrcHdr.font = [UIFont boldSystemFontOfSize:13];
    lrcHdr.text = @"歌词";
    [self.lyricsPeekCard addSubview:lrcHdr];

    self.lyricsPeekPreview = [[UILabel alloc] initWithFrame:CGRectMake(64, 8, w - 108, 18)];
    self.lyricsPeekPreview.backgroundColor = [UIColor clearColor];
    self.lyricsPeekPreview.textColor = [UIColor colorWithWhite:0.88f alpha:1.0f];
    self.lyricsPeekPreview.font = [UIFont systemFontOfSize:12];
    self.lyricsPeekPreview.text = @"轻触展开双语同步歌词";
    [self.lyricsPeekCard addSubview:self.lyricsPeekPreview];

    [self buildLyricsOverlay];
    [self registerNotifications];
    [self syncAllUI:NO];
}

- (void)buildLyricsOverlay {
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat top = [PMTheme topInset];

    self.lyricsOverlay = [[UIView alloc] initWithFrame:CGRectMake(0, h, w, h)];
    self.lyricsOverlay.backgroundColor = [UIColor colorWithWhite:0.08f alpha:0.96f];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    closeBtn.frame = CGRectMake(10, top + 6, 36, 36);
    [closeBtn setImage:[PMTheme icon:PMIconChevronDown size:22 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(closeLyricsOverlay) forControlEvents:UIControlEventTouchUpInside];
    [self.lyricsOverlay addSubview:closeBtn];

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(54, top + 12, w - 140, 22)];
    lbl.backgroundColor = [UIColor clearColor];
    lbl.textColor = [UIColor whiteColor];
    lbl.font = [UIFont boldSystemFontOfSize:15];
    lbl.text = @"歌词（轻触跳转进度）";
    [self.lyricsOverlay addSubview:lbl];

    self.transToggleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.transToggleBtn.frame = CGRectMake(w - 72, top + 10, 58, 26);
    self.transToggleBtn.layer.cornerRadius = 13;
    self.transToggleBtn.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    [self.transToggleBtn setTitle:@"译文" forState:UIControlStateNormal];
    [self.transToggleBtn addTarget:self action:@selector(toggleTranslation) forControlEvents:UIControlEventTouchUpInside];
    [self.lyricsOverlay addSubview:self.transToggleBtn];
    [self refreshTransButton];

    self.lyricsTable = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 48, w, h - top - 48) style:UITableViewStylePlain];
    self.lyricsTable.backgroundColor = [UIColor clearColor];
    self.lyricsTable.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.lyricsTable.dataSource = self;
    self.lyricsTable.delegate = self;
    [self.lyricsOverlay addSubview:self.lyricsTable];
    [self.view addSubview:self.lyricsOverlay];
}

- (void)refreshTransButton {
    BOOL on = [PMSettings sharedSettings].showLyricTranslation;
    self.transToggleBtn.backgroundColor = on ? [PMTheme accentGreen] : [PMTheme cardColor];
    [self.transToggleBtn setTitleColor:(on ? [UIColor blackColor] : [PMTheme secondaryTextColor]) forState:UIControlStateNormal];
}

- (void)toggleTranslation {
    PMSettings *s = [PMSettings sharedSettings];
    s.showLyricTranslation = !s.showLyricTranslation;
    [s save];
    [self refreshTransButton];
    [self.lyricsTable reloadData];
}

- (void)openLyricsOverlay {
    CGFloat dur = [PMSettings sharedSettings].lowPowerMode ? 0.0f : 0.22f;
    [UIView animateWithDuration:dur animations:^{
        self.lyricsOverlay.frame = self.view.bounds;
    }];
    [self.lyricsTable reloadData];
}

- (void)closeLyricsOverlay {
    CGFloat dur = [PMSettings sharedSettings].lowPowerMode ? 0.0f : 0.20f;
    [UIView animateWithDuration:dur animations:^{
        self.lyricsOverlay.frame = CGRectMake(0, self.view.bounds.size.height, self.view.bounds.size.width, self.view.bounds.size.height);
    }];
}

- (void)registerNotifications {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onTrackChanged) name:PMPlayerTrackDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onStateChanged) name:PMPlayerStateDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onProgressChanged) name:PMPlayerProgressDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onColorChanged) name:PMPlayerDominantColorDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onLyricsChanged) name:PMPlayerLyricsDidUpdateNotification object:nil];
    [nc addObserver:self selector:@selector(onStateChanged) name:PMCacheDidUpdateNotification object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)syncAllUI:(BOOL)animated {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    PMTrack *t = eng.currentTrack;
    self.contextLabel.text = t ? [NSString stringWithFormat:@"%@ · %@", t.album.length > 0 ? t.album : @"正在播放", PMAPISourceName(t.source)] : @"PrismMusic";
    self.titleLabel.text = t ? t.title : @"未播放歌曲";
    [self.artistButton setTitle:(t.artist.length > 0 ? [NSString stringWithFormat:@"%@ ›", t.artist] : @"") forState:UIControlStateNormal];
    self.coverImageView.image = eng.currentArtwork ?: [PMTheme placeholderArtworkOfSize:240];
    [self updateGradient:eng.dominantColor animated:animated];
    [self onStateChanged];
    [self onProgressChanged];
    [self onLyricsChanged];
}

- (void)updateGradient:(UIColor *)topColor animated:(BOOL)animated {
    UIColor *c = topColor ?: [PMTheme defaultCoverTint];
    NSArray *colors = [NSArray arrayWithObjects:(id)c.CGColor, (id)[PMTheme backgroundColor].CGColor, nil];
    if (animated && ![PMSettings sharedSettings].lowPowerMode) {
        CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"colors"];
        anim.fromValue = self.bgGradient.colors;
        anim.toValue = colors;
        anim.duration = 0.35;
        [self.bgGradient addAnimation:anim forKey:@"colorFade"];
    }
    self.bgGradient.colors = colors;
}

- (void)onTrackChanged { [self syncAllUI:YES]; }
- (void)onColorChanged {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    self.coverImageView.image = eng.currentArtwork ?: [PMTheme placeholderArtworkOfSize:240];
    [self updateGradient:eng.dominantColor animated:YES];
}

- (void)onStateChanged {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    PMTrack *t = eng.currentTrack;
    UIImage *playImg = [PMTheme icon:(eng.isPlaying ? PMIconPause : PMIconPlay) size:26 color:[UIColor blackColor]];
    [self.playPauseBtn setImage:playImg forState:UIControlStateNormal];

    BOOL fav = [[PMCacheManager sharedManager] isFavorite:t];
    [self.heartBtn setImage:[PMTheme icon:(fav ? PMIconHeartFilled : PMIconHeartOutline) size:24 color:(fav ? [PMTheme accentGreen] : [UIColor whiteColor])]
                   forState:UIControlStateNormal];

    BOOL cached = [[PMCacheManager sharedManager] isTrackCached:t];
    [self.cacheBtn setImage:[PMTheme icon:(cached ? PMIconCached : PMIconDownload) size:24 color:(cached ? [PMTheme accentGreen] : [UIColor whiteColor])]
                   forState:UIControlStateNormal];
}

- (void)onProgressChanged {
    PMPlayerEngine *eng = [PMPlayerEngine sharedEngine];
    if (!self.isSeeking) {
        self.progressSlider.maximumValue = (float)(eng.duration > 0 ? eng.duration : 1.0);
        self.progressSlider.value = (float)eng.currentTime;
    }
    self.elapsedLabel.text = [PMTheme formatTime:eng.currentTime];
    NSTimeInterval rem = fmax(0.0, eng.duration - eng.currentTime);
    self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [PMTheme formatTime:rem]];

    // Sync active lyric line (binary/linear scan on 2Hz tick — super cheap!)
    NSArray *lines = eng.currentLyrics;
    if (lines.count > 0) {
        NSInteger newIdx = -1;
        for (NSInteger i = 0; i < (NSInteger)lines.count; i++) {
            PMLyricLine *l = [lines objectAtIndex:i];
            if (l.time <= eng.currentTime + 0.25) newIdx = i;
            else break;
        }
        if (newIdx != self.activeLyricIndex && newIdx >= 0) {
            self.activeLyricIndex = newIdx;
            PMLyricLine *active = [lines objectAtIndex:newIdx];
            self.lyricsPeekPreview.text = active.text;
            if (self.lyricsOverlay.frame.origin.y < 10) {
                [self.lyricsTable reloadData];
                NSIndexPath *ip = [NSIndexPath indexPathForRow:newIdx inSection:0];
                [self.lyricsTable scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:![PMSettings sharedSettings].lowPowerMode];
            }
        }
    }
}

- (void)onLyricsChanged {
    self.activeLyricIndex = -1;
    NSArray *lines = [PMPlayerEngine sharedEngine].currentLyrics;
    self.lyricsPeekPreview.text = lines.count > 0 ? @"轻触展开双语同步歌词" : @"暂无歌词";
    [self.lyricsTable reloadData];
}

- (void)dismissSelf { [self dismissModalViewControllerAnimated:YES]; }
- (void)tapPlayPause { [[PMPlayerEngine sharedEngine] togglePlayPause]; }
- (void)tapNext { [[PMPlayerEngine sharedEngine] playNext]; }
- (void)tapPrev { [[PMPlayerEngine sharedEngine] playPrevious]; }
- (void)sliderTouchDown { self.isSeeking = YES; }
- (void)sliderTouchUp {
    self.isSeeking = NO;
    [[PMPlayerEngine sharedEngine] seekToTime:self.progressSlider.value];
}

- (void)toggleHeart {
    [[PMCacheManager sharedManager] toggleFavorite:[PMPlayerEngine sharedEngine].currentTrack];
    [self onStateChanged];
}

- (void)tapCache {
    PMTrack *t = [PMPlayerEngine sharedEngine].currentTrack;
    if (!t) return;
    if ([[PMCacheManager sharedManager] isTrackCached:t]) {
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:@"已离线缓存" message:@"该歌曲与歌词已保存到本地，无网络也可播放。" delegate:nil cancelButtonTitle:@"好" otherButtonTitles:nil];
        [av show];
        return;
    }
    [[PMMusicAPI sharedAPI] resolvePlayURLForTrack:t completion:^(NSString *playURL, BOOL isLocalFile, NSError *error) {
        if (!playURL.length || isLocalFile) return;
        [[PMCacheManager sharedManager] cacheTrack:t fromPlayURL:playURL progress:nil completion:^(BOOL success, NSError *err) {
            [self onStateChanged];
        }];
    }];
}

- (void)openArtistPage {
    PMTrack *t = [PMPlayerEngine sharedEngine].currentTrack;
    if (!t || t.artist.length == 0) return;
    PMArtist *a = [[PMArtist alloc] init];
    a.source = t.source;
    a.artistId = t.artistId;
    a.name = t.artist;
    a.avatarURL = t.coverURL;
    PMDetailViewController *vc = [[PMDetailViewController alloc] initWithArtist:a];
    [self presentModalViewController:vc animated:YES];
}

- (void)showMoreMenu {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"更多操作"
                                                       delegate:self
                                              cancelButtonTitle:@"取消"
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"查看歌手作品主页", @"缓存当前歌曲与歌词", @"重新拉取歌词", nil];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 0) [self openArtistPage];
    else if (buttonIndex == 1) [self tapCache];
    else if (buttonIndex == 2) [[PMPlayerEngine sharedEngine] reloadLyrics];
}

#pragma mark - Lyrics TableView

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *lines = [PMPlayerEngine sharedEngine].currentLyrics;
    return lines.count > 0 ? lines.count : 1;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray *lines = [PMPlayerEngine sharedEngine].currentLyrics;
    if (lines.count == 0) return 80.0f;
    PMLyricLine *l = [lines objectAtIndex:indexPath.row];
    BOOL showTr = [PMSettings sharedSettings].showLyricTranslation && l.translation.length > 0;
    return showTr ? 58.0f : 38.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PMLrcCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 2;
        cell.detailTextLabel.numberOfLines = 2;
    }
    NSArray *lines = [PMPlayerEngine sharedEngine].currentLyrics;
    if (lines.count == 0) {
        cell.textLabel.text = @"暂无同步歌词";
        cell.textLabel.textColor = [PMTheme secondaryTextColor];
        cell.textLabel.font = [UIFont systemFontOfSize:15];
        cell.detailTextLabel.text = @"可在设置中切换 网易云 / 酷我 / 酷狗 歌词源";
        cell.detailTextLabel.textColor = [UIColor grayColor];
        return cell;
    }
    PMLyricLine *l = [lines objectAtIndex:indexPath.row];
    BOOL active = (indexPath.row == self.activeLyricIndex);
    cell.textLabel.text = l.text;
    cell.textLabel.font = active ? [UIFont boldSystemFontOfSize:16] : [UIFont systemFontOfSize:14];
    cell.textLabel.textColor = active ? [UIColor whiteColor] : [UIColor colorWithWhite:0.65f alpha:1.0f];

    BOOL showTr = [PMSettings sharedSettings].showLyricTranslation && l.translation.length > 0;
    cell.detailTextLabel.text = showTr ? l.translation : nil;
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
    cell.detailTextLabel.textColor = active ? [PMTheme accentGreen] : [UIColor colorWithWhite:0.50f alpha:1.0f];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray *lines = [PMPlayerEngine sharedEngine].currentLyrics;
    if (indexPath.row < (NSInteger)lines.count) {
        PMLyricLine *l = [lines objectAtIndex:indexPath.row];
        [[PMPlayerEngine sharedEngine] seekToTime:l.time];
    }
}

@end
