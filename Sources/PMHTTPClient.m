#import "PMHTTPClient.h"
#import "PMSettings.h"
#import "PMCacheManager.h"

NSString *PMToHTTPURL(NSString *url) {
    if (!url || url.length == 0) return @"";
    if ([PMSettings sharedSettings].forceHTTP && [url hasPrefix:@"https://"]) {
        return [@"http://" stringByAppendingString:[url substringFromIndex:8]];
    }
    return url;
}

NSString *PMURLEncode(NSString *str) {
    if (!str) return @"";
    CFStringRef escaped = CFURLCreateStringByAddingPercentEscapes(
        kCFAllocatorDefault,
        (__bridge CFStringRef)str,
        NULL,
        CFSTR("!*'();:@&=+$,/?%#[] "),
        kCFStringEncodingUTF8
    );
    return (__bridge_transfer NSString *)escaped ?: @"";
}

// Pure C Base64 decoder (100% iOS 5.0 compatible, no iOS 7 API dependency)
NSData *PMBase64Decode(NSString *base64String) {
    if (!base64String.length) return nil;
    static const signed char kTable[256] = {
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,62,-1,-1,-1,63,
        52,53,54,55,56,57,58,59,60,61,-1,-1,-1,-2,-1,-1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,10,11,12,13,14,
        15,16,17,18,19,20,21,22,23,24,25,-1,-1,-1,-1,-1,
        -1,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,
        41,42,43,44,45,46,47,48,49,50,51,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1
    };
    const char *bytes = [base64String UTF8String];
    NSUInteger len = strlen(bytes);
    NSMutableData *outData = [NSMutableData dataWithCapacity:(len * 3) / 4];
    int val = 0, valb = -8;
    for (NSUInteger i = 0; i < len; i++) {
        signed char c = kTable[(unsigned char)bytes[i]];
        if (c == -1) continue;
        if (c == -2) break;
        val = (val << 6) + c;
        valb += 6;
        if (valb >= 0) {
            unsigned char b = (unsigned char)((val >> valb) & 0xFF);
            [outData appendBytes:&b length:1];
            valb -= 8;
        }
    }
    return outData;
}

@interface PMHTTPClient ()
@property (nonatomic, strong) NSOperationQueue *networkQueue;
@property (nonatomic, strong) NSCache *imageCache;
@property (nonatomic, assign) dispatch_queue_t decodeQueue;
@end

@implementation PMHTTPClient

+ (PMHTTPClient *)sharedClient {
    static PMHTTPClient *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PMHTTPClient alloc] init];
    });
    return instance;
}

- (id)init {
    self = [super init];
    if (self) {
        _networkQueue = [[NSOperationQueue alloc] init];
        _networkQueue.maxConcurrentOperationCount = 3; // Gentle on iPhone 4 CPU & radio
        _imageCache = [[NSCache alloc] init];
        _imageCache.countLimit = 28;                   // ~6MB ceiling prevents Jetsam
        _decodeQueue = dispatch_queue_create("com.prismmusic.imgdecode", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)clearMemoryImageCache {
    [self.imageCache removeAllObjects];
}

- (void)GET:(NSString *)urlString
    headers:(NSDictionary *)headers
 completion:(void (^)(NSData *data, NSError *error))completion {
    NSString *finalURL = PMToHTTPURL(urlString);
    NSURL *url = [NSURL URLWithString:finalURL];
    if (!url) {
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(nil, [NSError errorWithDomain:@"PMHTTP" code:-1 userInfo:nil]);
            });
        }
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url
                                                       cachePolicy:NSURLRequestUseProtocolCachePolicy
                                                   timeoutInterval:12.0];
    [req setValue:@"Mozilla/5.0 (iPhone; CPU iPhone OS 6_1 like Mac OS X) AppleWebKit/536.26" forHTTPHeaderField:@"User-Agent"];
    [req setValue:@"application/json, text/plain, */*" forHTTPHeaderField:@"Accept"];
    if (headers) {
        for (NSString *k in headers) {
            [req setValue:[headers objectForKey:k] forHTTPHeaderField:k];
        }
    }

    [NSURLConnection sendAsynchronousRequest:req queue:self.networkQueue completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(data, err);
            });
        }
    }];
}

- (void)GETJSON:(NSString *)urlString
        headers:(NSDictionary *)headers
     completion:(void (^)(id json, NSError *error))completion {
    [self GET:urlString headers:headers completion:^(NSData *data, NSError *error) {
        if (error || !data || data.length == 0) {
            if (completion) completion(nil, error);
            return;
        }
        NSError *jsonErr = nil;
        id obj = [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingAllowFragments error:&jsonErr];
        if (completion) completion(obj, jsonErr);
    }];
}

- (UIImage *)downscaleImageData:(NSData *)data maxPixels:(CGFloat)maxPixels {
    UIImage *raw = [UIImage imageWithData:data];
    if (!raw) return nil;
    CGSize sz = raw.size;
    CGFloat maxDim = fmaxf(sz.width, sz.height);
    if (maxDim <= maxPixels || maxDim <= 0) return raw;
    CGFloat ratio = maxPixels / maxDim;
    CGSize target = CGSizeMake(floorf(sz.width * ratio), floorf(sz.height * ratio));
    UIGraphicsBeginImageContextWithOptions(target, YES, 1.0f);
    [raw drawInRect:CGRectMake(0, 0, target.width, target.height)];
    UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return scaled ?: raw;
}

- (void)loadImageAtURL:(NSString *)urlString
            targetSize:(CGFloat)pixelSize
            completion:(void (^)(UIImage *image))completion {
    if (!urlString || urlString.length == 0) {
        if (completion) completion(nil);
        return;
    }
    CGFloat cap = [PMSettings sharedSettings].lowPowerMode ? fminf(pixelSize, 160.0f) : pixelSize;
    NSString *finalURL = PMToHTTPURL(urlString);
    NSString *cacheKey = [NSString stringWithFormat:@"%@_%.0f", finalURL, cap];

    UIImage *mem = [self.imageCache objectForKey:cacheKey];
    if (mem) {
        if (completion) completion(mem);
        return;
    }

    // Check disk cover cache first
    NSData *diskData = [[PMCacheManager sharedManager] cachedCoverDataForURL:finalURL];
    if (diskData) {
        dispatch_async(self.decodeQueue, ^{
            UIImage *img = [self downscaleImageData:diskData maxPixels:cap];
            if (img) [self.imageCache setObject:img forKey:cacheKey];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(img);
            });
        });
        return;
    }

    [self GET:finalURL headers:nil completion:^(NSData *data, NSError *error) {
        if (!data || error) {
            if (completion) completion(nil);
            return;
        }
        [[PMCacheManager sharedManager] saveCoverData:data forURL:finalURL];
        dispatch_async(self.decodeQueue, ^{
            UIImage *img = [self downscaleImageData:data maxPixels:cap];
            if (img) [self.imageCache setObject:img forKey:cacheKey];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(img);
            });
        });
    }];
}

@end
