#import "PMPlayerEngine.h"
#import "PMMusicAPI.h"
#import "PMHTTPClient.h"
#import "PMCacheManager.h"
#import "PMTheme.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

NSString * const PMPlayerTrackDidChangeNotification = @"PMPlayerTrackDidChangeNotification";
NSString * const PMPlayerStateDidChangeNotification = @"PMPlayerStateDidChangeNotification";
NSString * const PMPlayerProgressDidChangeNotification = @"PMPlayerProgressDidChangeNotification";
NSString * const PMPlayerDominantColorDidChangeNotification = @"PMPlayerDominantColorDidChangeNotification";
NSString * const PMPlayerLyricsDidUpdateNotification = @"PMPlayerLyricsDidUpdateNotification";

@interface PMPlayerEngine ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) NSTimer *progressTimer;
@property (nonatomic, strong, readwrite) PMTrack *currentTrack;
@property (nonatomic, strong, readwrite) NSArray *queue;
@property (nonatomic, assign, readwrite) NSInteger currentIndex;
@property (nonatomic, assign, readwrite) BOOL isPlaying;
@property (nonatomic, assign, readwrite) BOOL isLoading;
@property (nonatomic, assign, readwrite) NSTimeInterval currentTime;
@property (nonatomic, assign, readwrite) NSTimeInterval duration;
@property (nonatomic, strong, readwrite) UIImage *currentArtwork;
@property (nonatomic, strong, readwrite) UIColor *dominantColor;
@property (nonatomic, strong, readwrite) NSArray *currentLyrics;
@property (nonatomic, assign) BOOL inBackground;
@end

@implementation PMPlayerEngine

+ (PMPlayerEngine *)sharedEngine {
    static PMPlayerEngine *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PMPlayerEngine alloc] init];
    });
    return instance;
}

- (id)init {
    self = [super init];
    if (self) {
        _dominantColor = [PMTheme defaultCoverTint];
        _currentIndex = -1;
        [self configureAudioSession];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(playerItemDidReachEnd:)
                                                     name:AVPlayerItemDidPlayToEndTimeNotification
                                                   object:nil];
    }
    return self;
}

- (void)configureAudioSession {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setCategory:AVAudioSessionCategoryPlayback error:&err];
    [session setActive:YES error:&err];
}

- (void)playTrack:(PMTrack *)track inQueue:(NSArray *)queue {
    if (!track) return;
    self.queue = queue.count > 0 ? [NSArray arrayWithArray:queue] : [NSArray arrayWithObject:track];
    NSInteger idx = [self.queue indexOfObject:track];
    self.currentIndex = (idx != NSNotFound) ? idx : 0;
    self.currentTrack = track;
    self.isLoading = YES;
    self.isPlaying = NO;
    self.currentTime = 0;
    self.duration = track.duration > 0 ? track.duration : 0;
    self.currentLyrics = nil;
    self.currentArtwork = nil;

    [[PMCacheManager sharedManager] recordPlayHistory:track];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerTrackDidChangeNotification object:track];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerLyricsDidUpdateNotification object:nil];

    // Load cover & extract dominant color asynchronously
    [self loadArtworkAndColorForTrack:track];

    // Fetch bilingual lyrics asynchronously
    [self reloadLyrics];

    // Resolve stream URL via Kuwo playback bridge (or local offline cache)
    NSString *expectedKey = [track uniqueKey];
    [[PMMusicAPI sharedAPI] resolvePlayURLForTrack:track completion:^(NSString *playURL, BOOL isLocalFile, NSError *error) {
        if (![[self.currentTrack uniqueKey] isEqualToString:expectedKey]) return;
        self.isLoading = NO;
        if (!playURL.length) {
            self.isPlaying = NO;
            [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerStateDidChangeNotification object:nil];
            return;
        }
        NSURL *assetURL = isLocalFile ? [NSURL fileURLWithPath:playURL] : [NSURL URLWithString:playURL];
        AVPlayerItem *item = [AVPlayerItem playerItemWithURL:assetURL];
        if (!self.player) {
            self.player = [AVPlayer playerWithPlayerItem:item];
        } else {
            [self.player replaceCurrentItemWithPlayerItem:item];
        }
        [self.player play];
        self.isPlaying = YES;
        [self startTimerIfNeeded];
        [self updateNowPlayingInfo];
        [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerStateDidChangeNotification object:nil];

        // Refresh cover if Kuwo bridge discovered a cover URL
        if (!self.currentArtwork && track.coverURL.length > 0) {
            [self loadArtworkAndColorForTrack:track];
        }
    }];
}

- (void)loadArtworkAndColorForTrack:(PMTrack *)track {
    if (!track.coverURL.length) return;
    NSString *expectedKey = [track uniqueKey];
    [[PMHTTPClient sharedClient] loadImageAtURL:track.coverURL targetSize:320.0f completion:^(UIImage *image) {
        if (!image || ![[self.currentTrack uniqueKey] isEqualToString:expectedKey]) return;
        self.currentArtwork = image;
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            UIColor *dom = [PMTheme dominantColorFromImage:image];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (![[self.currentTrack uniqueKey] isEqualToString:expectedKey]) return;
                self.dominantColor = dom;
                [self updateNowPlayingInfo];
                [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerDominantColorDidChangeNotification object:dom];
            });
        });
    }];
}

- (void)reloadLyrics {
    PMTrack *track = self.currentTrack;
    if (!track) return;
    NSString *expectedKey = [track uniqueKey];
    [[PMMusicAPI sharedAPI] fetchLyricsForTrack:track completion:^(NSArray *lyricLines, NSError *error) {
        if (![[self.currentTrack uniqueKey] isEqualToString:expectedKey]) return;
        self.currentLyrics = lyricLines;
        [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerLyricsDidUpdateNotification object:lyricLines];
    }];
}

- (void)togglePlayPause {
    if (self.isPlaying) [self pause];
    else [self resume];
}

- (void)pause {
    [self.player pause];
    self.isPlaying = NO;
    [self stopTimer];
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerStateDidChangeNotification object:nil];
}

- (void)resume {
    if (!self.player && self.currentTrack) {
        [self playTrack:self.currentTrack inQueue:self.queue];
        return;
    }
    [self.player play];
    self.isPlaying = YES;
    [self startTimerIfNeeded];
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerStateDidChangeNotification object:nil];
}

- (void)playNext {
    if (self.queue.count == 0) return;
    NSInteger nextIdx = (self.currentIndex + 1) % self.queue.count;
    [self playTrack:[self.queue objectAtIndex:nextIdx] inQueue:self.queue];
}

- (void)playPrevious {
    if (self.queue.count == 0) return;
    if (self.currentTime > 3.0) {
        [self seekToTime:0];
        return;
    }
    NSInteger prevIdx = self.currentIndex - 1;
    if (prevIdx < 0) prevIdx = self.queue.count - 1;
    [self playTrack:[self.queue objectAtIndex:prevIdx] inQueue:self.queue];
}

- (void)seekToTime:(NSTimeInterval)seconds {
    if (!self.player) return;
    CMTime t = CMTimeMakeWithSeconds(seconds, 600);
    [self.player seekToTime:t];
    self.currentTime = seconds;
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerProgressDidChangeNotification object:nil];
}

- (void)playerItemDidReachEnd:(NSNotification *)note {
    if (note.object == self.player.currentItem) {
        [self playNext];
    }
}

#pragma mark - 2Hz Battery-Friendly Timer

- (void)startTimerIfNeeded {
    if (self.inBackground || !self.isPlaying) return;
    if (self.progressTimer) return;
    self.progressTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                          target:self
                                                        selector:@selector(tick)
                                                        userInfo:nil
                                                         repeats:YES];
}

- (void)stopTimer {
    [self.progressTimer invalidate];
    self.progressTimer = nil;
}

- (void)tick {
    if (!self.player || !self.player.currentItem) return;
    CMTime cur = self.player.currentTime;
    CMTime dur = self.player.currentItem.duration;
    if (CMTIME_IS_NUMERIC(cur)) {
        self.currentTime = CMTimeGetSeconds(cur);
    }
    if (CMTIME_IS_NUMERIC(dur) && CMTimeGetSeconds(dur) > 0) {
        self.duration = CMTimeGetSeconds(dur);
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:PMPlayerProgressDidChangeNotification object:nil];
}

- (void)applicationDidEnterBackground {
    self.inBackground = YES;
    [self stopTimer]; // Zero timer wakeups while screen is off!
}

- (void)applicationWillEnterForeground {
    self.inBackground = NO;
    if (self.isPlaying) {
        [self tick];
        [self startTimerIfNeeded];
    }
}

#pragma mark - Lock Screen MPNowPlayingInfoCenter (iOS 5.0+)

- (void)updateNowPlayingInfo {
    if (![MPNowPlayingInfoCenter class] || !self.currentTrack) return;
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    if (self.currentTrack.title) [info setObject:self.currentTrack.title forKey:MPMediaItemPropertyTitle];
    if (self.currentTrack.artist) [info setObject:self.currentTrack.artist forKey:MPMediaItemPropertyArtist];
    if (self.currentTrack.album) [info setObject:self.currentTrack.album forKey:MPMediaItemPropertyAlbumTitle];
    if (self.duration > 0) {
        [info setObject:[NSNumber numberWithDouble:self.duration] forKey:MPMediaItemPropertyPlaybackDuration];
    }
    [info setObject:[NSNumber numberWithDouble:self.currentTime] forKey:MPNowPlayingInfoPropertyElapsedPlaybackTime];
    [info setObject:[NSNumber numberWithFloat:(self.isPlaying ? 1.0f : 0.0f)] forKey:MPNowPlayingInfoPropertyPlaybackRate];
    if (self.currentArtwork) {
        MPMediaItemArtwork *art = [[MPMediaItemArtwork alloc] initWithImage:self.currentArtwork];
        [info setObject:art forKey:MPMediaItemPropertyArtwork];
    }
    [[MPNowPlayingInfoCenter defaultCenter] setNowPlayingInfo:info];
}

@end
