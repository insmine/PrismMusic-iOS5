#import "PMTheme.h"
#import <QuartzCore/QuartzCore.h>

#define PM_RGBA(r,g,b,a) [UIColor colorWithRed:(r)/255.0f green:(g)/255.0f blue:(b)/255.0f alpha:(a)]

@implementation PMTheme

+ (UIColor *)backgroundColor    { return PM_RGBA(18, 18, 18, 1.0f); }
+ (UIColor *)surfaceColor       { return PM_RGBA(24, 24, 24, 1.0f); }
+ (UIColor *)cardColor          { return PM_RGBA(40, 40, 40, 1.0f); }
+ (UIColor *)miniPlayerColor    { return PM_RGBA(36, 36, 36, 1.0f); }
+ (UIColor *)accentGreen        { return PM_RGBA(29, 185, 84, 1.0f); }
+ (UIColor *)primaryTextColor   { return [UIColor whiteColor]; }
+ (UIColor *)secondaryTextColor { return PM_RGBA(179, 179, 179, 1.0f); }
+ (UIColor *)dividerColor       { return PM_RGBA(44, 44, 44, 1.0f); }
+ (UIColor *)defaultCoverTint   { return PM_RGBA(82, 32, 26, 1.0f); }

+ (BOOL)isCompactScreen {
    return [UIScreen mainScreen].bounds.size.height <= 480.0f;
}

+ (CGFloat)topInset {
    // On iOS 7+, window root views extend behind the 20pt status bar.
    // On iOS 5/6, root views start below the 20pt status bar.
    NSString *ver = [[UIDevice currentDevice] systemVersion];
    if ([ver floatValue] >= 7.0f) {
        return 20.0f;
    }
    return 0.0f;
}

+ (UIColor *)dominantColorFromImage:(UIImage *)image {
    if (!image || !image.CGImage) return [self defaultCoverTint];

    const int dim = 16;
    unsigned char rawData[dim * dim * 4];
    memset(rawData, 0, sizeof(rawData));

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(rawData, dim, dim, 8, dim * 4, colorSpace,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(colorSpace);
    if (!ctx) return [self defaultCoverTint];

    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    CGContextDrawImage(ctx, CGRectMake(0, 0, dim, dim), image.CGImage);
    CGContextRelease(ctx);

    double totalR = 0, totalG = 0, totalB = 0, totalWeight = 0;
    double fallbackR = 0, fallbackG = 0, fallbackB = 0, fallbackCount = 0;

    for (int i = 0; i < dim * dim; i++) {
        int idx = i * 4;
        float r = rawData[idx] / 255.0f;
        float g = rawData[idx + 1] / 255.0f;
        float b = rawData[idx + 2] / 255.0f;

        float maxC = fmaxf(r, fmaxf(g, b));
        float minC = fminf(r, fminf(g, b));
        float delta = maxC - minC;
        float sat = (maxC > 0.001f) ? (delta / maxC) : 0.0f;
        float lum = 0.299f * r + 0.587f * g + 0.114f * b;

        fallbackR += r; fallbackG += g; fallbackB += b; fallbackCount += 1.0;

        // Ignore near-black and near-white washed pixels
        if (lum < 0.08f || lum > 0.92f) continue;

        double weight = 0.15 + (sat * sat * 2.5);
        totalR += r * weight;
        totalG += g * weight;
        totalB += b * weight;
        totalWeight += weight;
    }

    float outR, outG, outB;
    if (totalWeight > 0.1) {
        outR = (float)(totalR / totalWeight);
        outG = (float)(totalG / totalWeight);
        outB = (float)(totalB / totalWeight);
    } else if (fallbackCount > 0) {
        outR = (float)(fallbackR / fallbackCount);
        outG = (float)(fallbackG / fallbackCount);
        outB = (float)(fallbackB / fallbackCount);
    } else {
        return [self defaultCoverTint];
    }

    // Clamp brightness so Spotify white text always has strong contrast
    float lum = 0.299f * outR + 0.587f * outG + 0.114f * outB;
    if (lum > 0.42f) {
        float scale = 0.42f / lum;
        outR *= scale; outG *= scale; outB *= scale;
    } else if (lum < 0.16f && lum > 0.01f) {
        float scale = 0.16f / lum;
        outR = fminf(1.0f, outR * scale);
        outG = fminf(1.0f, outG * scale);
        outB = fminf(1.0f, outB * scale);
    }

    return [UIColor colorWithRed:outR green:outG blue:outB alpha:1.0f];
}

+ (UIImage *)icon:(PMIconType)type size:(CGFloat)size color:(UIColor *)color {
    CGFloat scale = [UIScreen mainScreen].scale;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    CGFloat w = size, h = size;
    CGFloat lw = fmaxf(1.6f, size * 0.085f);
    CGContextSetLineWidth(ctx, lw);

    switch (type) {
        case PMIconHome: {
            CGContextMoveToPoint(ctx, w * 0.14f, h * 0.48f);
            CGContextAddLineToPoint(ctx, w * 0.50f, h * 0.15f);
            CGContextAddLineToPoint(ctx, w * 0.86f, h * 0.48f);
            CGContextAddLineToPoint(ctx, w * 0.86f, h * 0.86f);
            CGContextAddLineToPoint(ctx, w * 0.60f, h * 0.86f);
            CGContextAddLineToPoint(ctx, w * 0.60f, h * 0.60f);
            CGContextAddLineToPoint(ctx, w * 0.40f, h * 0.60f);
            CGContextAddLineToPoint(ctx, w * 0.40f, h * 0.86f);
            CGContextAddLineToPoint(ctx, w * 0.14f, h * 0.86f);
            CGContextClosePath(ctx);
            CGContextFillPath(ctx);
            break;
        }
        case PMIconSearch: {
            CGFloat r = w * 0.28f;
            CGContextAddArc(ctx, w * 0.43f, h * 0.43f, r, 0, (CGFloat)(M_PI * 2), 0);
            CGContextStrokePath(ctx);
            CGContextMoveToPoint(ctx, w * 0.64f, h * 0.64f);
            CGContextAddLineToPoint(ctx, w * 0.86f, h * 0.86f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconLibrary: {
            CGContextMoveToPoint(ctx, w * 0.22f, h * 0.18f);
            CGContextAddLineToPoint(ctx, w * 0.22f, h * 0.82f);
            CGContextMoveToPoint(ctx, w * 0.44f, h * 0.18f);
            CGContextAddLineToPoint(ctx, w * 0.44f, h * 0.82f);
            CGContextMoveToPoint(ctx, w * 0.64f, h * 0.20f);
            CGContextAddLineToPoint(ctx, w * 0.84f, h * 0.80f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconPlay: {
            CGContextMoveToPoint(ctx, w * 0.28f, h * 0.18f);
            CGContextAddLineToPoint(ctx, w * 0.82f, h * 0.50f);
            CGContextAddLineToPoint(ctx, w * 0.28f, h * 0.82f);
            CGContextClosePath(ctx);
            CGContextFillPath(ctx);
            break;
        }
        case PMIconPause: {
            CGContextFillRect(ctx, CGRectMake(w * 0.24f, h * 0.18f, w * 0.18f, h * 0.64f));
            CGContextFillRect(ctx, CGRectMake(w * 0.58f, h * 0.18f, w * 0.18f, h * 0.64f));
            break;
        }
        case PMIconNext: {
            CGContextMoveToPoint(ctx, w * 0.18f, h * 0.20f);
            CGContextAddLineToPoint(ctx, w * 0.64f, h * 0.50f);
            CGContextAddLineToPoint(ctx, w * 0.18f, h * 0.80f);
            CGContextClosePath(ctx);
            CGContextFillPath(ctx);
            CGContextFillRect(ctx, CGRectMake(w * 0.70f, h * 0.20f, w * 0.13f, h * 0.60f));
            break;
        }
        case PMIconPrev: {
            CGContextFillRect(ctx, CGRectMake(w * 0.17f, h * 0.20f, w * 0.13f, h * 0.60f));
            CGContextMoveToPoint(ctx, w * 0.82f, h * 0.20f);
            CGContextAddLineToPoint(ctx, w * 0.36f, h * 0.50f);
            CGContextAddLineToPoint(ctx, w * 0.82f, h * 0.80f);
            CGContextClosePath(ctx);
            CGContextFillPath(ctx);
            break;
        }
        case PMIconHeartOutline:
        case PMIconHeartFilled: {
            CGContextMoveToPoint(ctx, w * 0.50f, h * 0.84f);
            CGContextAddCurveToPoint(ctx, w * 0.12f, h * 0.56f, w * 0.10f, h * 0.24f, w * 0.31f, h * 0.20f);
            CGContextAddCurveToPoint(ctx, w * 0.42f, h * 0.18f, w * 0.48f, h * 0.26f, w * 0.50f, h * 0.33f);
            CGContextAddCurveToPoint(ctx, w * 0.52f, h * 0.26f, w * 0.58f, h * 0.18f, w * 0.69f, h * 0.20f);
            CGContextAddCurveToPoint(ctx, w * 0.90f, h * 0.24f, w * 0.88f, h * 0.56f, w * 0.50f, h * 0.84f);
            CGContextClosePath(ctx);
            if (type == PMIconHeartFilled) CGContextFillPath(ctx);
            else CGContextStrokePath(ctx);
            break;
        }
        case PMIconDownload: {
            CGContextAddArc(ctx, w * 0.5f, h * 0.5f, w * 0.40f, 0, (CGFloat)(M_PI * 2), 0);
            CGContextStrokePath(ctx);
            CGContextMoveToPoint(ctx, w * 0.50f, h * 0.28f);
            CGContextAddLineToPoint(ctx, w * 0.50f, h * 0.68f);
            CGContextMoveToPoint(ctx, w * 0.35f, h * 0.54f);
            CGContextAddLineToPoint(ctx, w * 0.50f, h * 0.70f);
            CGContextAddLineToPoint(ctx, w * 0.65f, h * 0.54f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconCached: {
            CGContextAddArc(ctx, w * 0.5f, h * 0.5f, w * 0.42f, 0, (CGFloat)(M_PI * 2), 0);
            CGContextFillPath(ctx);
            [[UIColor blackColor] setStroke];
            CGContextSetLineWidth(ctx, lw * 1.15f);
            CGContextMoveToPoint(ctx, w * 0.30f, h * 0.52f);
            CGContextAddLineToPoint(ctx, w * 0.44f, h * 0.66f);
            CGContextAddLineToPoint(ctx, w * 0.72f, h * 0.36f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconChevronDown: {
            CGContextMoveToPoint(ctx, w * 0.20f, h * 0.35f);
            CGContextAddLineToPoint(ctx, w * 0.50f, h * 0.66f);
            CGContextAddLineToPoint(ctx, w * 0.80f, h * 0.35f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconBack: {
            CGContextMoveToPoint(ctx, w * 0.65f, h * 0.20f);
            CGContextAddLineToPoint(ctx, w * 0.32f, h * 0.50f);
            CGContextAddLineToPoint(ctx, w * 0.65f, h * 0.80f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconMore: {
            CGFloat r = w * 0.08f;
            CGContextFillEllipseInRect(ctx, CGRectMake(w * 0.20f - r, h * 0.5f - r, r * 2, r * 2));
            CGContextFillEllipseInRect(ctx, CGRectMake(w * 0.50f - r, h * 0.5f - r, r * 2, r * 2));
            CGContextFillEllipseInRect(ctx, CGRectMake(w * 0.80f - r, h * 0.5f - r, r * 2, r * 2));
            break;
        }
        case PMIconHistory: {
            CGContextAddArc(ctx, w * 0.5f, h * 0.5f, w * 0.38f, 0, (CGFloat)(M_PI * 2), 0);
            CGContextStrokePath(ctx);
            CGContextMoveToPoint(ctx, w * 0.50f, h * 0.28f);
            CGContextAddLineToPoint(ctx, w * 0.50f, h * 0.52f);
            CGContextAddLineToPoint(ctx, w * 0.68f, h * 0.62f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconSettings: {
            CGContextAddArc(ctx, w * 0.5f, h * 0.5f, w * 0.22f, 0, (CGFloat)(M_PI * 2), 0);
            CGContextStrokePath(ctx);
            for (int i = 0; i < 8; i++) {
                CGFloat a = (CGFloat)(i * M_PI / 4.0);
                CGContextMoveToPoint(ctx, w * 0.5f + cosf(a) * w * 0.28f, h * 0.5f + sinf(a) * h * 0.28f);
                CGContextAddLineToPoint(ctx, w * 0.5f + cosf(a) * w * 0.42f, h * 0.5f + sinf(a) * h * 0.42f);
            }
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconLyrics: {
            CGContextMoveToPoint(ctx, w * 0.20f, h * 0.30f);
            CGContextAddLineToPoint(ctx, w * 0.80f, h * 0.30f);
            CGContextMoveToPoint(ctx, w * 0.20f, h * 0.52f);
            CGContextAddLineToPoint(ctx, w * 0.68f, h * 0.52f);
            CGContextMoveToPoint(ctx, w * 0.20f, h * 0.74f);
            CGContextAddLineToPoint(ctx, w * 0.54f, h * 0.74f);
            CGContextStrokePath(ctx);
            break;
        }
        case PMIconArtist: {
            CGContextAddArc(ctx, w * 0.5f, h * 0.34f, w * 0.18f, 0, (CGFloat)(M_PI * 2), 0);
            CGContextStrokePath(ctx);
            CGContextAddArc(ctx, w * 0.5f, h * 0.90f, w * 0.34f, (CGFloat)M_PI, 0, 0);
            CGContextStrokePath(ctx);
            break;
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)placeholderArtworkOfSize:(CGFloat)size {
    static UIImage *cached = nil;
    if (cached && cached.size.width >= size) return cached;
    CGFloat s = fmaxf(size, 120.0f);
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), YES, 1.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[self cardColor] setFill];
    CGContextFillRect(ctx, CGRectMake(0, 0, s, s));
    [[UIColor colorWithWhite:0.35f alpha:1.0f] setFill];
    CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.28f, s * 0.52f, s * 0.20f, s * 0.16f));
    CGContextFillRect(ctx, CGRectMake(s * 0.44f, s * 0.24f, s * 0.06f, s * 0.36f));
    CGContextFillRect(ctx, CGRectMake(s * 0.44f, s * 0.24f, s * 0.24f, s * 0.08f));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    cached = img;
    return img;
}

+ (NSString *)formatTime:(NSTimeInterval)seconds {
    if (isnan(seconds) || isinf(seconds) || seconds < 0) seconds = 0;
    int total = (int)seconds;
    int m = total / 60;
    int s = total % 60;
    return [NSString stringWithFormat:@"%d:%02d", m, s];
}

@end
