#import "PMSettings.h"

NSString * const PMSettingsDidChangeNotification = @"PMSettingsDidChangeNotification";

@implementation PMSettings

+ (PMSettings *)sharedSettings {
    static PMSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PMSettings alloc] init];
    });
    return instance;
}

- (id)init {
    self = [super init];
    if (self) {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        NSString *sSrc = [ud objectForKey:@"pm_searchSource"];
        _searchSource = sSrc ? PMAPISourceFromKey(sSrc) : PMAPISourceKuwo;

        NSString *lSrc = [ud objectForKey:@"pm_lyricSource"];
        _lyricSource = lSrc ? PMAPISourceFromKey(lSrc) : PMAPISourceNetease;

        NSString *aSrc = [ud objectForKey:@"pm_artistSource"];
        _artistSource = aSrc ? PMAPISourceFromKey(aSrc) : PMAPISourceNetease;

        NSString *br = [ud objectForKey:@"pm_bitrate"];
        _bitrate = br.length > 0 ? br : @"128kmp3";

        NSString *kuwo = [ud objectForKey:@"pm_kuwoBaseURL"];
        _kuwoBaseURL = kuwo.length > 0 ? kuwo : @"http://kuwo.bfmzdx.cn";

        NSString *netease = [ud objectForKey:@"pm_neteaseBaseURL"];
        _neteaseBaseURL = netease.length > 0 ? netease : @"http://music.163.com";

        NSString *tr = [ud objectForKey:@"pm_translateAPIURL"];
        _translateAPIURL = tr ? tr : @"";

        if ([ud objectForKey:@"pm_lowPowerMode"] != nil) {
            _lowPowerMode = [ud boolForKey:@"pm_lowPowerMode"];
        } else {
            _lowPowerMode = NO;
        }

        if ([ud objectForKey:@"pm_showLyricTranslation"] != nil) {
            _showLyricTranslation = [ud boolForKey:@"pm_showLyricTranslation"];
        } else {
            _showLyricTranslation = YES;
        }

        if ([ud objectForKey:@"pm_forceHTTP"] != nil) {
            _forceHTTP = [ud boolForKey:@"pm_forceHTTP"];
        } else {
            _forceHTTP = YES; // Essential for iOS 5/6 legacy TLS compatibility
        }
    }
    return self;
}

- (void)save {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setObject:PMAPISourceKey(self.searchSource) forKey:@"pm_searchSource"];
    [ud setObject:PMAPISourceKey(self.lyricSource) forKey:@"pm_lyricSource"];
    [ud setObject:PMAPISourceKey(self.artistSource) forKey:@"pm_artistSource"];
    [ud setObject:(self.bitrate ?: @"128kmp3") forKey:@"pm_bitrate"];
    [ud setObject:(self.kuwoBaseURL ?: @"http://kuwo.bfmzdx.cn") forKey:@"pm_kuwoBaseURL"];
    [ud setObject:(self.neteaseBaseURL ?: @"http://music.163.com") forKey:@"pm_neteaseBaseURL"];
    [ud setObject:(self.translateAPIURL ?: @"") forKey:@"pm_translateAPIURL"];
    [ud setBool:self.lowPowerMode forKey:@"pm_lowPowerMode"];
    [ud setBool:self.showLyricTranslation forKey:@"pm_showLyricTranslation"];
    [ud setBool:self.forceHTTP forKey:@"pm_forceHTTP"];
    [ud synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMSettingsDidChangeNotification object:nil];
}

@end
