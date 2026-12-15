#import "PMCacheManager.h"
#import "PMHTTPClient.h"

NSString * const PMCacheDidUpdateNotification = @"PMCacheDidUpdateNotification";

// Internal streaming downloader to avoid holding whole MP3 in iPhone 4 RAM
@interface PMFileDownloader : NSObject <NSURLConnectionDataDelegate>
@property (nonatomic, copy) NSString *destPath;
@property (nonatomic, strong) NSFileHandle *fileHandle;
@property (nonatomic, assign) long long expectedLength;
@property (nonatomic, assign) long long receivedLength;
@property (nonatomic, copy) void (^progressBlock)(float);
@property (nonatomic, copy) void (^completionBlock)(BOOL, NSError *);
@property (nonatomic, strong) NSURLConnection *connection;
@end

@implementation PMFileDownloader

- (void)startURL:(NSString *)urlString toPath:(NSString *)path {
    self.destPath = path;
    NSURL *url = [NSURL URLWithString:PMToHTTPURL(urlString)];
    if (!url) {
        if (self.completionBlock) self.completionBlock(NO, [NSError errorWithDomain:@"PMCache" code:-1 userInfo:nil]);
        return;
    }
    [[NSFileManager defaultManager] createFileAtPath:path contents:nil attributes:nil];
    self.fileHandle = [NSFileHandle fileHandleForWritingAtPath:path];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:25.0];
    self.connection = [[NSURLConnection alloc] initWithRequest:req delegate:self startImmediately:YES];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    self.expectedLength = [response expectedContentLength];
    self.receivedLength = 0;
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    if (self.fileHandle) {
        [self.fileHandle writeData:data];
    }
    self.receivedLength += data.length;
    if (self.expectedLength > 0 && self.progressBlock) {
        float p = (float)self.receivedLength / (float)self.expectedLength;
        self.progressBlock(fminf(1.0f, p));
    }
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    BOOL ok = (self.receivedLength > 4096); // Reject tiny error HTML responses
    if (!ok) {
        [[NSFileManager defaultManager] removeItemAtPath:self.destPath error:nil];
    }
    if (self.completionBlock) self.completionBlock(ok, nil);
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    [[NSFileManager defaultManager] removeItemAtPath:self.destPath error:nil];
    if (self.completionBlock) self.completionBlock(NO, error);
}

@end

@interface PMCacheManager ()
@property (nonatomic, copy) NSString *baseDir;
@property (nonatomic, copy) NSString *audioDir;
@property (nonatomic, copy) NSString *lyricsDir;
@property (nonatomic, copy) NSString *coversDir;
@property (nonatomic, copy) NSString *metaDir;
@property (nonatomic, strong) NSMutableArray *cachedList;
@property (nonatomic, strong) NSMutableArray *favoritesList;
@property (nonatomic, strong) NSMutableArray *historyList;
@property (nonatomic, strong) NSMutableDictionary *bridgeMap;
@property (nonatomic, strong) NSMutableSet *activeDownloaders;
@end

@implementation PMCacheManager

+ (PMCacheManager *)sharedManager {
    static PMCacheManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PMCacheManager alloc] init];
    });
    return instance;
}

- (id)init {
    self = [super init];
    if (self) {
        NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        NSString *docs = [paths objectAtIndex:0];
        _baseDir = [docs stringByAppendingPathComponent:@"PrismOffline"];
        _audioDir = [_baseDir stringByAppendingPathComponent:@"audio"];
        _lyricsDir = [_baseDir stringByAppendingPathComponent:@"lyrics"];
        _coversDir = [_baseDir stringByAppendingPathComponent:@"covers"];
        _metaDir = [_baseDir stringByAppendingPathComponent:@"meta"];

        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:_audioDir withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:_lyricsDir withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:_coversDir withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:_metaDir withIntermediateDirectories:YES attributes:nil error:nil];

        _activeDownloaders = [NSMutableSet set];
        _cachedList = [self loadTrackListFromFile:@"cached_tracks.json"];
        _favoritesList = [self loadTrackListFromFile:@"favorites.json"];
        _historyList = [self loadTrackListFromFile:@"history.json"];
        _bridgeMap = [self loadDictFromFile:@"bridge_map.json"];
    }
    return self;
}

- (NSString *)safeFileName:(NSString *)raw {
    unsigned long hash = 5381;
    const char *str = [raw UTF8String];
    if (str) {
        int c;
        while ((c = *str++)) {
            hash = ((hash << 5) + hash) + (unsigned long)c;
        }
    }
    return [NSString stringWithFormat:@"%lx", hash];
}

- (NSMutableArray *)loadTrackListFromFile:(NSString *)name {
    NSString *path = [self.metaDir stringByAppendingPathComponent:name];
    NSData *data = [NSData dataWithContentsOfFile:path];
    NSMutableArray *res = [NSMutableArray array];
    if (!data) return res;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSArray class]]) {
        for (NSDictionary *d in obj) {
            PMTrack *t = [PMTrack trackFromDictionary:d];
            if (t) [res addObject:t];
        }
    }
    return res;
}

- (void)saveTrackList:(NSArray *)list toFile:(NSString *)name {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:list.count];
    for (PMTrack *t in list) {
        [arr addObject:[t toDictionary]];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:arr options:0 error:nil];
    if (data) {
        [data writeToFile:[self.metaDir stringByAppendingPathComponent:name] atomically:YES];
    }
}

- (NSMutableDictionary *)loadDictFromFile:(NSString *)name {
    NSString *path = [self.metaDir stringByAppendingPathComponent:name];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return [NSMutableDictionary dictionary];
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSDictionary class]]) {
        return [NSMutableDictionary dictionaryWithDictionary:obj];
    }
    return [NSMutableDictionary dictionary];
}

- (void)saveDict:(NSDictionary *)dict toFile:(NSString *)name {
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
    if (data) {
        [data writeToFile:[self.metaDir stringByAppendingPathComponent:name] atomically:YES];
    }
}

#pragma mark - Audio Cache

- (NSString *)cachedAudioPathForTrack:(PMTrack *)track {
    if (!track) return nil;
    NSString *fname = [[self safeFileName:[track uniqueKey]] stringByAppendingPathExtension:@"mp3"];
    return [self.audioDir stringByAppendingPathComponent:fname];
}

- (BOOL)isTrackCached:(PMTrack *)track {
    NSString *path = [self cachedAudioPathForTrack:track];
    return path && [[NSFileManager defaultManager] fileExistsAtPath:path];
}

- (void)cacheTrack:(PMTrack *)track
       fromPlayURL:(NSString *)urlString
          progress:(void (^)(float progress))progressBlock
        completion:(void (^)(BOOL success, NSError *error))completion {
    if (!track || !urlString.length) {
        if (completion) completion(NO, nil);
        return;
    }
    NSString *dest = [self cachedAudioPathForTrack:track];
    PMFileDownloader *dl = [[PMFileDownloader alloc] init];
    [self.activeDownloaders addObject:dl];
    __weak PMFileDownloader *weakDl = dl;
    dl.progressBlock = progressBlock;
    dl.completionBlock = ^(BOOL success, NSError *error) {
        if (weakDl) [self.activeDownloaders removeObject:weakDl];
        if (success) {
            [self upsertTrack:track inList:self.cachedList maxCount:500];
            [self saveTrackList:self.cachedList toFile:@"cached_tracks.json"];
            [[NSNotificationCenter defaultCenter] postNotificationName:PMCacheDidUpdateNotification object:nil];
        }
        if (completion) completion(success, error);
    };
    [dl startURL:urlString toPath:dest];
}

- (void)removeCachedTrack:(PMTrack *)track {
    if (!track) return;
    NSString *path = [self cachedAudioPathForTrack:track];
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    NSString *key = [track uniqueKey];
    for (NSInteger i = self.cachedList.count - 1; i >= 0; i--) {
        PMTrack *t = [self.cachedList objectAtIndex:i];
        if ([[t uniqueKey] isEqualToString:key]) {
            [self.cachedList removeObjectAtIndex:i];
        }
    }
    [self saveTrackList:self.cachedList toFile:@"cached_tracks.json"];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMCacheDidUpdateNotification object:nil];
}

- (NSArray *)allCachedTracks {
    return [NSArray arrayWithArray:self.cachedList];
}

#pragma mark - Lyrics Cache

- (NSString *)lyricsPathForTrack:(PMTrack *)track {
    NSString *fname = [[self safeFileName:[track uniqueKey]] stringByAppendingPathExtension:@"json"];
    return [self.lyricsDir stringByAppendingPathComponent:fname];
}

- (NSArray *)cachedLyricsForTrack:(PMTrack *)track {
    if (!track) return nil;
    NSData *data = [NSData dataWithContentsOfFile:[self lyricsPathForTrack:track]];
    if (!data) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *lines = [NSMutableArray array];
    for (NSDictionary *d in obj) {
        PMLyricLine *l = [PMLyricLine lineFromDictionary:d];
        if (l) [lines addObject:l];
    }
    return lines.count > 0 ? lines : nil;
}

- (void)saveLyrics:(NSArray *)lines forTrack:(PMTrack *)track {
    if (!track || lines.count == 0) return;
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:lines.count];
    for (PMLyricLine *l in lines) {
        [arr addObject:[l toDictionary]];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:arr options:0 error:nil];
    if (data) {
        [data writeToFile:[self lyricsPathForTrack:track] atomically:YES];
    }
}

#pragma mark - Cover Cache

- (NSString *)coverPathForURL:(NSString *)urlString {
    return [self.coversDir stringByAppendingPathComponent:[[self safeFileName:urlString] stringByAppendingPathExtension:@"img"]];
}

- (NSData *)cachedCoverDataForURL:(NSString *)urlString {
    if (!urlString.length) return nil;
    return [NSData dataWithContentsOfFile:[self coverPathForURL:urlString]];
}

- (void)saveCoverData:(NSData *)data forURL:(NSString *)urlString {
    if (!data.length || !urlString.length) return;
    [data writeToFile:[self coverPathForURL:urlString] atomically:YES];
}

#pragma mark - Bridge Map

- (NSString *)bridgedKuwoRidForTrackKey:(NSString *)trackKey {
    if (!trackKey.length) return nil;
    return [self.bridgeMap objectForKey:trackKey];
}

- (void)saveBridgedKuwoRid:(NSString *)rid forTrackKey:(NSString *)trackKey {
    if (!rid.length || !trackKey.length) return;
    [self.bridgeMap setObject:rid forKey:trackKey];
    [self saveDict:self.bridgeMap toFile:@"bridge_map.json"];
}

#pragma mark - Favorites & History

- (void)upsertTrack:(PMTrack *)track inList:(NSMutableArray *)list maxCount:(NSUInteger)maxCount {
    NSString *key = [track uniqueKey];
    for (NSInteger i = list.count - 1; i >= 0; i--) {
        PMTrack *t = [list objectAtIndex:i];
        if ([[t uniqueKey] isEqualToString:key]) {
            [list removeObjectAtIndex:i];
        }
    }
    [list insertObject:track atIndex:0];
    while (list.count > maxCount) {
        [list removeLastObject];
    }
}

- (BOOL)isFavorite:(PMTrack *)track {
    if (!track) return NO;
    NSString *key = [track uniqueKey];
    for (PMTrack *t in self.favoritesList) {
        if ([[t uniqueKey] isEqualToString:key]) return YES;
    }
    return NO;
}

- (void)toggleFavorite:(PMTrack *)track {
    if (!track) return;
    if ([self isFavorite:track]) {
        NSString *key = [track uniqueKey];
        for (NSInteger i = self.favoritesList.count - 1; i >= 0; i--) {
            if ([[[self.favoritesList objectAtIndex:i] uniqueKey] isEqualToString:key]) {
                [self.favoritesList removeObjectAtIndex:i];
            }
        }
    } else {
        [self upsertTrack:track inList:self.favoritesList maxCount:500];
    }
    [self saveTrackList:self.favoritesList toFile:@"favorites.json"];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMCacheDidUpdateNotification object:nil];
}

- (NSArray *)favoriteTracks {
    return [NSArray arrayWithArray:self.favoritesList];
}

- (void)recordPlayHistory:(PMTrack *)track {
    if (!track) return;
    [self upsertTrack:track inList:self.historyList maxCount:60];
    [self saveTrackList:self.historyList toFile:@"history.json"];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMCacheDidUpdateNotification object:nil];
}

- (NSArray *)recentTracks {
    return [NSArray arrayWithArray:self.historyList];
}

#pragma mark - Storage Info

- (unsigned long long)folderSizeAtPath:(NSString *)folderPath {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm subpathsAtPath:folderPath];
    unsigned long long total = 0;
    for (NSString *p in files) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:[folderPath stringByAppendingPathComponent:p] error:nil];
        total += [attrs fileSize];
    }
    return total;
}

- (unsigned long long)totalCacheBytes {
    return [self folderSizeAtPath:self.audioDir]
         + [self folderSizeAtPath:self.lyricsDir]
         + [self folderSizeAtPath:self.coversDir];
}

- (NSString *)formattedCacheSize {
    double bytes = (double)[self totalCacheBytes];
    if (bytes < 1024.0) return @"0 KB";
    if (bytes < 1024.0 * 1024.0) return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
    return [NSString stringWithFormat:@"%.1f MB", bytes / (1024.0 * 1024.0)];
}

- (void)clearAllCaches {
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in [NSArray arrayWithObjects:self.audioDir, self.lyricsDir, self.coversDir, nil]) {
        NSArray *files = [fm contentsOfDirectoryAtPath:dir error:nil];
        for (NSString *f in files) {
            [fm removeItemAtPath:[dir stringByAppendingPathComponent:f] error:nil];
        }
    }
    [self.cachedList removeAllObjects];
    [self saveTrackList:self.cachedList toFile:@"cached_tracks.json"];
    [[PMHTTPClient sharedClient] clearMemoryImageCache];
    [[NSNotificationCenter defaultCenter] postNotificationName:PMCacheDidUpdateNotification object:nil];
}

@end
