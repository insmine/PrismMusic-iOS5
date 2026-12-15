#import <UIKit/UIKit.h>

NSString *PMToHTTPURL(NSString *url);
NSString *PMURLEncode(NSString *str);
NSData *PMBase64Decode(NSString *base64String);

@interface PMHTTPClient : NSObject

+ (PMHTTPClient *)sharedClient;

- (void)GET:(NSString *)urlString
    headers:(NSDictionary *)headers
 completion:(void (^)(NSData *data, NSError *error))completion;

- (void)GETJSON:(NSString *)urlString
        headers:(NSDictionary *)headers
     completion:(void (^)(id json, NSError *error))completion;

- (void)loadImageAtURL:(NSString *)urlString
            targetSize:(CGFloat)pixelSize
            completion:(void (^)(UIImage *image))completion;

- (void)clearMemoryImageCache;

@end
