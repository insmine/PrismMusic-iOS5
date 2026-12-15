#import "PMModels.h"

NSString *PMAPISourceName(PMAPISource source) {
    switch (source) {
        case PMAPISourceKuwo: return @"酷我";
        case PMAPISourceNetease: return @"网易云";
        case PMAPISourceKugou: return @"酷狗";
        case PMAPISourceITunes: return @"iTunes";
        default: return @"酷我";
    }
}

NSString *PMAPISourceKey(PMAPISource source) {
    switch (source) {
        case PMAPISourceKuwo: return @"kuwo";
        case PMAPISourceNetease: return @"netease";
        case PMAPISourceKugou: return @"kugou";
        case PMAPISourceITunes: return @"itunes";
        default: return @"kuwo";
    }
}

PMAPISource PMAPISourceFromKey(NSString *key) {
    if ([key isEqualToString:@"netease"]) return PMAPISourceNetease;
    if ([key isEqualToString:@"kugou"]) return PMAPISourceKugou;
    if ([key isEqualToString:@"itunes"]) return PMAPISourceITunes;
    return PMAPISourceKuwo;
}

@implementation PMTrack

- (NSString *)uniqueKey {
    NSString *src = PMAPISourceKey(self.source);
    NSString *tid = self.trackId.length > 0 ? self.trackId : (self.kuwoRid.length > 0 ? self.kuwoRid : @"0");
    return [NSString stringWithFormat:@"%@_%@", src, tid];
}

- (NSDictionary *)toDictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    if (self.trackId) [d setObject:self.trackId forKey:@"trackId"];
    [d setObject:PMAPISourceKey(self.source) forKey:@"source"];
    if (self.title) [d setObject:self.title forKey:@"title"];
    if (self.artist) [d setObject:self.artist forKey:@"artist"];
    if (self.artistId) [d setObject:self.artistId forKey:@"artistId"];
    if (self.album) [d setObject:self.album forKey:@"album"];
    if (self.albumId) [d setObject:self.albumId forKey:@"albumId"];
    if (self.coverURL) [d setObject:self.coverURL forKey:@"coverURL"];
    [d setObject:[NSNumber numberWithDouble:self.duration] forKey:@"duration"];
    if (self.kuwoRid) [d setObject:self.kuwoRid forKey:@"kuwoRid"];
    if (self.kugouHash) [d setObject:self.kugouHash forKey:@"kugouHash"];
    return d;
}

+ (PMTrack *)trackFromDictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    PMTrack *t = [[PMTrack alloc] init];
    t.trackId = [dict objectForKey:@"trackId"];
    t.source = PMAPISourceFromKey([dict objectForKey:@"source"]);
    t.title = [dict objectForKey:@"title"];
    t.artist = [dict objectForKey:@"artist"];
    t.artistId = [dict objectForKey:@"artistId"];
    t.album = [dict objectForKey:@"album"];
    t.albumId = [dict objectForKey:@"albumId"];
    t.coverURL = [dict objectForKey:@"coverURL"];
    NSNumber *dur = [dict objectForKey:@"duration"];
    t.duration = dur ? [dur doubleValue] : 0;
    t.kuwoRid = [dict objectForKey:@"kuwoRid"];
    t.kugouHash = [dict objectForKey:@"kugouHash"];
    return t;
}

@end

@implementation PMArtist
@end

@implementation PMAlbum
@end

@implementation PMLyricLine

- (NSDictionary *)toDictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    [d setObject:[NSNumber numberWithDouble:self.time] forKey:@"t"];
    if (self.text) [d setObject:self.text forKey:@"l"];
    if (self.translation) [d setObject:self.translation forKey:@"tr"];
    return d;
}

+ (PMLyricLine *)lineFromDictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    PMLyricLine *line = [[PMLyricLine alloc] init];
    NSNumber *t = [dict objectForKey:@"t"];
    line.time = t ? [t doubleValue] : 0;
    line.text = [dict objectForKey:@"l"];
    line.translation = [dict objectForKey:@"tr"];
    return line;
}

@end
