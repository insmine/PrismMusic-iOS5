ARCHS = armv7
TARGET = iphone:clang:10.3:5.0

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = PrismMusic

PrismMusic_FILES = \
	Sources/PMAppDelegate.m \
	Sources/PMCacheManager.m \
	Sources/PMDetailViewController.m \
	Sources/PMHTTPClient.m \
	Sources/PMHomeViewController.m \
	Sources/PMLibraryViewController.m \
	Sources/PMModels.m \
	Sources/PMMusicAPI.m \
	Sources/PMNowPlayingViewController.m \
	Sources/PMPlayerEngine.m \
	Sources/PMSearchViewController.m \
	Sources/PMSettings.m \
	Sources/PMSettingsViewController.m \
	Sources/PMTheme.m \
	Sources/main.m

PrismMusic_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore AVFoundation CoreMedia MediaPlayer
PrismMusic_CFLAGS = -fobjc-arc -Os -Wno-deprecated-declarations
PrismMusic_LDFLAGS = -Wl,-dead_strip

include $(THEOS_MAKE_PATH)/application.mk
