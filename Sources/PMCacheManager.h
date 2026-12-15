#import <Foundation/Foundation.h>
#import "PMModels.h"

extern NSString * const PMCacheDidUpdateNotification;

@interface PMCacheManager : NSObject

+ (PMCacheManager *)sharedManager;

// Offline Audio Cache
- (BOOL)isTrackCached:(PMTrack *)track;
- (NSString *)cachedAudioPathForTrack:(PMTrack *)track;
- (void)cacheTrack:(PMTrack *)track
       fromPlayURL:(NSString *)urlString
          progress:(void (^)(float progress))progressBlock
        completion:(void (^)(BOOL success, NSError *error))completion;
- (void)removeCachedTrack:(PMTrack *)track;
- (NSArray *)allCachedTracks;

// Lyrics Cache
- (NSArray *)cachedLyricsForTrack:(PMTrack *)track;
- (void)saveLyrics:(NSArray *)lines forTrack:(PMTrack *)track;

// Cover Disk Cache
- (NSData *)cachedCoverDataForURL:(NSString *)urlString;
- (void)saveCoverData:(NSData *)data forURL:(NSString *)urlString;

// Bridged Kuwo RID mapping cache
- (NSString *)bridgedKuwoRidForTrackKey:(NSString *)trackKey;
- (void)saveBridgedKuwoRid:(NSString *)rid forTrackKey:(NSString *)trackKey;

// Favorites & History
- (BOOL)isFavorite:(PMTrack *)track;
- (void)toggleFavorite:(PMTrack *)track;
- (NSArray *)favoriteTracks;

- (void)recordPlayHistory:(PMTrack *)track;
- (NSArray *)recentTracks;

// Storage info
- (unsigned long long)totalCacheBytes;
- (NSString *)formattedCacheSize;
- (void)clearAllCaches;

@end
