#import <UIKit/UIKit.h>

typedef enum {
    PMIconHome = 0,
    PMIconSearch,
    PMIconLibrary,
    PMIconPlay,
    PMIconPause,
    PMIconNext,
    PMIconPrev,
    PMIconHeartOutline,
    PMIconHeartFilled,
    PMIconDownload,
    PMIconCached,
    PMIconChevronDown,
    PMIconMore,
    PMIconHistory,
    PMIconSettings,
    PMIconLyrics,
    PMIconArtist,
    PMIconBack
} PMIconType;

@interface PMTheme : NSObject

// Spotify Dark Palette
+ (UIColor *)backgroundColor;      // #121212
+ (UIColor *)surfaceColor;         // #181818
+ (UIColor *)cardColor;            // #282828
+ (UIColor *)miniPlayerColor;      // #242424
+ (UIColor *)accentGreen;          // #1DB954
+ (UIColor *)primaryTextColor;     // #FFFFFF
+ (UIColor *)secondaryTextColor;   // #B3B3B3
+ (UIColor *)dividerColor;         // #2A2A2A
+ (UIColor *)defaultCoverTint;     // #3E2723

// Responsive legacy device metrics (iPhone 4: 320x480 vs iPhone 5: 320x568)
+ (BOOL)isCompactScreen;
+ (CGFloat)topInset;

// Fast A4/A5-friendly dominant cover color extraction (< 2ms via 16x16 bitmap)
+ (UIColor *)dominantColorFromImage:(UIImage *)image;

// Crisp CoreGraphics vector icons (no missing assets, @1x/@2x Retina sharp)
+ (UIImage *)icon:(PMIconType)type size:(CGFloat)size color:(UIColor *)color;
+ (UIImage *)placeholderArtworkOfSize:(CGFloat)size;

// Time formatting
+ (NSString *)formatTime:(NSTimeInterval)seconds;

@end
