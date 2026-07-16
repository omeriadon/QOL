@import AppKit;

#import "QOLCursorController.h"
#import "QOLFolderLookController.h"

@interface QOLCursorRuntime : NSObject
@end

@implementation QOLCursorRuntime

+ (void)load {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *packageType = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundlePackageType"] ?: @"";
        NSString *bundleIdentifier = NSBundle.mainBundle.bundleIdentifier ?: @"";
        NSString *processName = NSProcessInfo.processInfo.processName;
        NSSet<NSString *> *knownSystemUI = [NSSet setWithArray:@[
            @"Dock", @"SystemUIServer", @"ControlCenter", @"NotificationCenter",
            @"notificationcenterui", @"WindowManager", @"MenuBarAgent",
            @"ControlStrip", @"TextInputMenuAgent", @"NowPlaying",
            @"Spotlight", @"SpotlightUI", @"ScreenSaverEngine"
        ]];
        BOOL finder = [bundleIdentifier isEqualToString:@"com.apple.finder"];
        if (!finder && ![packageType isEqualToString:@"APPL"] &&
            ![knownSystemUI containsObject:processName]) return;
        [QOLCursorController install];
        if (finder) [QOLFolderLookController install];
    });
}

@end
