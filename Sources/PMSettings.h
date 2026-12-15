#import <Foundation/Foundation.h>
#import "PMModels.h"

extern NSString * const PMSettingsDidChangeNotification;

@interface PMSettings : NSObject
@property (nonatomic, assign) PMAPISource searchSource;
@property (nonatomic, assign) PMAPISource lyricSource;
@property (nonatomic, assign) PMAPISource artistSource;
@property (nonatomic, copy) NSString *bitrate;          // @"128kmp3" or @"320kmp3"
@property (nonatomic, copy) NSString *kuwoBaseURL;      // Default: http://kuwo.bfmzdx.cn
@property (nonatomic, copy) NSString *neteaseBaseURL;   // Default: http://music.163.com
@property (nonatomic, copy) NSString *translateAPIURL;  // Optional custom HTTP translate endpoint
@property (nonatomic, assign) BOOL lowPowerMode;
@property (nonatomic, assign) BOOL showLyricTranslation;
@property (nonatomic, assign) BOOL forceHTTP;

+ (PMSettings *)sharedSettings;
- (void)save;
@end
