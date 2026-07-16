@import AppKit;

#import <dlfcn.h>

#import "QOLCursorGlobalController.h"

typedef uint32_t (*QOLSLSMainConnectionIDFunction)(void);
typedef const char *_Nullable (*QOLSLSCursorNameFunction)(int cursorID);
typedef int (*QOLSLSCopyRegisteredCursorImagesFunction)(
    uint32_t connectionID,
    char *cursorName,
    CGSize *imageSize,
    CGPoint *hotSpot,
    NSUInteger *frameCount,
    CGFloat *frameDuration,
    CFArrayRef _Nullable * _Nonnull images
);

static NSString *const QOLCursorClientDiagnosticPath =
    @"/private/var/ammonia/core/tweaks/.qol-cursor-client-diagnostic.plist";

static void QOLWriteCursorClientDiagnostic(void) {
    QOLSLSMainConnectionIDFunction mainConnection =
        (QOLSLSMainConnectionIDFunction)dlsym(RTLD_DEFAULT, "SLSMainConnectionID");
    QOLSLSCursorNameFunction cursorName =
        (QOLSLSCursorNameFunction)dlsym(RTLD_DEFAULT, "SLSCursorNameForSystemCursor");
    QOLSLSCopyRegisteredCursorImagesFunction copyImages =
        (QOLSLSCopyRegisteredCursorImagesFunction)dlsym(RTLD_DEFAULT, "SLSCopyRegisteredCursorImages");
    void *registerImages = dlsym(RTLD_DEFAULT, "SLSRegisterCursorWithImages");
    void *setRegistered = dlsym(RTLD_DEFAULT, "SLSSetRegisteredCursor");

    NSMutableDictionary<NSString *, id> *result = [@{
        @"date": @([NSDate.date timeIntervalSince1970]),
        @"process": NSProcessInfo.processInfo.processName,
        @"mainConnectionAvailable": @(mainConnection != NULL),
        @"cursorNameAvailable": @(cursorName != NULL),
        @"copyImagesAvailable": @(copyImages != NULL),
        @"registerImagesAvailable": @(registerImages != NULL),
        @"setRegisteredAvailable": @(setRegistered != NULL),
        @"diagnosticOnly": @YES
    } mutableCopy];

    if (mainConnection) result[@"connectionID"] = @(mainConnection());

    if (cursorName) {
        NSMutableDictionary<NSString *, NSString *> *names = [NSMutableDictionary dictionary];
        for (int cursorID = 0; cursorID <= 63; cursorID++) {
            const char *name = cursorName(cursorID);
            if (!name || name[0] == '\0') continue;
            NSString *value = [NSString stringWithUTF8String:name];
            if (value.length > 0) names[[NSString stringWithFormat:@"%d", cursorID]] = value;
        }
        result[@"systemCursorNames"] = names;
    }

    if (mainConnection && copyImages) {
        NSArray<NSString *> *identifiers = @[
            @"com.apple.coregraphics.Arrow",
            @"com.apple.coregraphics.IBeam",
            @"com.apple.cursor.3",
            @"com.apple.cursor.4",
            @"com.apple.cursor.13",
            @"com.apple.cursor.17",
            @"com.apple.cursor.18",
            @"com.apple.cursor.19",
            @"com.apple.cursor.21",
            @"com.apple.cursor.22",
            @"com.apple.cursor.23"
        ];
        NSMutableDictionary<NSString *, id> *copies = [NSMutableDictionary dictionary];
        uint32_t connectionID = mainConnection();
        for (NSString *identifier in identifiers) {
            CGSize size = CGSizeZero;
            CGPoint hotSpot = CGPointZero;
            NSUInteger frameCount = 0;
            CGFloat frameDuration = 0;
            CFArrayRef images = NULL;
            int error = copyImages(connectionID, (char *)identifier.UTF8String, &size, &hotSpot,
                                   &frameCount, &frameDuration, &images);
            copies[identifier] = @{
                @"error": @(error),
                @"width": @(size.width),
                @"height": @(size.height),
                @"hotSpotX": @(hotSpot.x),
                @"hotSpotY": @(hotSpot.y),
                @"frameCount": @(frameCount),
                @"imageCount": @(images ? CFArrayGetCount(images) : 0)
            };
            if (images) CFRelease(images);
        }
        result[@"copyResults"] = copies;
    }

    [result writeToFile:QOLCursorClientDiagnosticPath atomically:YES];
}

@implementation QOLCursorGlobalController

+ (void)install {
    QOLWriteCursorClientDiagnostic();
}

@end
