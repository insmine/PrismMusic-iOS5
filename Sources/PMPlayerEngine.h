#import <UIKit/UIKit.h>
#import "PMModels.h"

extern NSString * const PMPlayerTrackDidChangeNotification;
extern NSString * const PMPlayerStateDidChangeNotification;
extern NSString * const PMPlayerProgressDidChangeNotification;
extern NSString * const PMPlayerDominantColorDidChangeNotification;
extern NSString * const PMPlayerLyricsDidUpdateNotification;

@interface PMPlayerEngine : NSObject

@property (nonatomic, strong, readonly) PMTrack *currentTrack;
@property (nonatomic, strong, readonly) NSArray *queue;
@property (nonatomic, assign, readonly) NSInteger currentIndex;
@property (nonatomic, assign, readonly) BOOL isPlaying;
@property (nonatomic, assign, readonly) BOOL isLoading;
@property (nonatomic, assign, readonly) NSTimeInterval currentTime;
@property (nonatomic, assign, readonly) NSTimeInterval duration;
@property (nonatomic, strong, readonly) UIImage *currentArtwork;
@property (nonatomic, strong, readonly) UIColor *dominantColor;
@property (nonatomic, strong, readonly) NSArray *currentLyrics;

+ (PMPlayerEngine *)sharedEngine;

- (void)playTrack:(PMTrack *)track inQueue:(NSArray *)queue;
- (void)togglePlayPause;
- (void)pause;
- (void)resume;
- (void)playNext;
- (void)playPrevious;
- (void)seekToTime:(NSTimeInterval)seconds;
- (void)reloadLyrics;

// Power management hooks called from AppDelegate
- (void)applicationDidEnterBackground;
- (void)applicationWillEnterForeground;

@end
