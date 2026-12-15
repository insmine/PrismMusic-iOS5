#import <Foundation/Foundation.h>

typedef enum {
    PMAPISourceKuwo = 0,
    PMAPISourceNetease = 1,
    PMAPISourceKugou = 2,
    PMAPISourceITunes = 3
} PMAPISource;

NSString *PMAPISourceName(PMAPISource source);
NSString *PMAPISourceKey(PMAPISource source);
PMAPISource PMAPISourceFromKey(NSString *key);

@interface PMTrack : NSObject
@property (nonatomic, copy) NSString *trackId;
@property (nonatomic, assign) PMAPISource source;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *artistId;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, copy) NSString *albumId;
@property (nonatomic, copy) NSString *coverURL;
@property (nonatomic, assign) NSTimeInterval duration;
@property (nonatomic, copy) NSString *kuwoRid;
@property (nonatomic, copy) NSString *kugouHash;
@property (nonatomic, copy) NSString *playURL;

- (NSString *)uniqueKey;
- (NSDictionary *)toDictionary;
+ (PMTrack *)trackFromDictionary:(NSDictionary *)dict;
@end

@interface PMArtist : NSObject
@property (nonatomic, copy) NSString *artistId;
@property (nonatomic, assign) PMAPISource source;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *avatarURL;
@property (nonatomic, assign) NSInteger songCount;
@property (nonatomic, assign) NSInteger albumCount;
@property (nonatomic, copy) NSString *bio;
@end

@interface PMAlbum : NSObject
@property (nonatomic, copy) NSString *albumId;
@property (nonatomic, assign) PMAPISource source;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *artistId;
@property (nonatomic, copy) NSString *coverURL;
@property (nonatomic, copy) NSString *publishDate;
@property (nonatomic, assign) NSInteger trackCount;
@end

@interface PMLyricLine : NSObject
@property (nonatomic, assign) NSTimeInterval time;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSString *translation;

- (NSDictionary *)toDictionary;
+ (PMLyricLine *)lineFromDictionary:(NSDictionary *)dict;
@end
