#import <Foundation/Foundation.h>
#import "PMModels.h"

@interface PMMusicAPI : NSObject

+ (PMMusicAPI *)sharedAPI;

// Unified Multi-Source Search (Tracks / Artists / Albums)
- (void)searchTracks:(NSString *)keyword
                page:(NSInteger)page
              source:(PMAPISource)source
          completion:(void (^)(NSArray *tracks, NSError *error))completion;

- (void)searchArtists:(NSString *)keyword
                 page:(NSInteger)page
               source:(PMAPISource)source
           completion:(void (^)(NSArray *artists, NSError *error))completion;

- (void)searchAlbums:(NSString *)keyword
                page:(NSInteger)page
              source:(PMAPISource)source
          completion:(void (^)(NSArray *albums, NSError *error))completion;

// Primary Playback Bridge (Kuwo API from user's HTML)
- (void)resolvePlayURLForTrack:(PMTrack *)track
                    completion:(void (^)(NSString *playURL, BOOL isLocalFile, NSError *error))completion;

// Lyrics + Chinese Translation API (NetEase bilingual, Kuwo, Kugou, + fallback translator)
- (void)fetchLyricsForTrack:(PMTrack *)track
                 completion:(void (^)(NSArray *lyricLines, NSError *error))completion;

// Artist Profile & Works Page (歌手作品主页)
- (void)fetchArtistWorks:(PMArtist *)artist
              completion:(void (^)(PMArtist *updatedArtist, NSArray *topTracks, NSArray *albums, NSError *error))completion;

// Album Tracklist
- (void)fetchAlbumTracks:(PMAlbum *)album
              completion:(void (^)(NSArray *tracks, NSError *error))completion;

// LRC Parser helper
+ (NSArray *)parseLRC:(NSString *)lrcText translationLRC:(NSString *)transLRC;

@end
