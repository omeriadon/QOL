@import AppKit;

#import <dlfcn.h>

#import "QOLCursorGlobalController.h"
#import "QOLPreferences.h"

typedef uint32_t (*QOLSLSMainConnectionIDFunction)(void);
typedef int (*QOLSLSCopyRegisteredCursorImagesFunction)(
    uint32_t connectionID,
    char *cursorName,
    CGSize *imageSize,
    CGPoint *hotSpot,
    NSUInteger *frameCount,
    CGFloat *frameDuration,
    CFArrayRef _Nullable * _Nonnull images
);
typedef int (*QOLSLSRegisterCursorWithImagesFunction)(
    uint32_t connectionID,
    char *cursorName,
    bool setGlobally,
    bool instantly,
    CGSize cursorSize,
    CGPoint hotSpot,
    NSUInteger frameCount,
    CGFloat frameDuration,
    CFArrayRef images,
    int *seed
);

static NSString *const QOLArrowIdentifier = @"com.apple.coregraphics.Arrow";
static NSString *const QOLCursorResultPath =
    @"/private/var/ammonia/core/tweaks/.qol-cursor-client-result.plist";

static QOLSLSMainConnectionIDFunction QOLMainConnection;
static QOLSLSCopyRegisteredCursorImagesFunction QOLCopyCursorImages;
static QOLSLSRegisterCursorWithImagesFunction QOLRegisterCursorImages;
static NSArray *QOLNativeArrowImages;
static CGSize QOLNativeArrowSize;
static CGPoint QOLNativeArrowHotSpot;
static NSUInteger QOLNativeArrowFrameCount;
static CGFloat QOLNativeArrowFrameDuration;

static NSColor *QOLResolvedColor(NSString *key, NSColor *fallback, NSString *opacityKey, double fallbackOpacity) {
    CGFloat opacity = MIN(MAX(QOLDouble(opacityKey, fallbackOpacity), 0.05), 1.0);
    return [QOLColor(key, fallback) colorWithAlphaComponent:opacity];
}

static CGImageRef QOLRenderArrow(CGFloat scale) CF_RETURNS_RETAINED {
    CGFloat cursorSize = MIN(MAX(QOLDouble(@"cursorSize", 22.0), 6.0), 64.0);
    NSInteger pixels = MAX(1, (NSInteger)ceil(cursorSize * scale));
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL
                    pixelsWide:pixels
                    pixelsHigh:pixels
                 bitsPerSample:8
               samplesPerPixel:4
                      hasAlpha:YES
                      isPlanar:NO
                colorSpaceName:NSCalibratedRGBColorSpace
                   bytesPerRow:0
                  bitsPerPixel:0];
    bitmap.size = NSMakeSize(cursorSize, cursorSize);
    NSGraphicsContext *context = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    if (!context) return NULL;

    NSColor *fill = QOLResolvedColor(@"cursorFillColor", NSColor.blackColor,
                                     @"cursorFillOpacity", 1.0);
    NSColor *outline = QOLResolvedColor(@"cursorOutlineColor", NSColor.whiteColor,
                                        @"cursorOutlineOpacity", 0.92);
    BOOL outlineEnabled = QOLBool(@"cursorOutlineEnabled", YES);
    CGFloat outlineWidth = MIN(MAX(QOLDouble(@"cursorOutlineWidth", 1.5), 0.5), 5.0);
    NSString *style = QOLString(@"cursorShapeStyle", @"roundedRectangle");

    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = context;
    [NSColor.clearColor setFill];
    NSRectFill(NSMakeRect(0, 0, cursorSize, cursorSize));

    if ([style isEqualToString:@"sfArrow"]) {
        CGFloat inset = outlineEnabled ? MIN(outlineWidth, cursorSize * 0.16) : 0;
        NSRect symbolRect = NSInsetRect(NSMakeRect(0, 0, cursorSize, cursorSize), inset, inset);
        NSImage *symbol = [NSImage imageWithSystemSymbolName:@"pointer.arrow.ipad"
                                  accessibilityDescription:nil];
        if (!symbol) symbol = [NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil];
        if (outlineEnabled && symbol) {
            NSImageSymbolConfiguration *outlineConfiguration =
                [NSImageSymbolConfiguration configurationWithPaletteColors:@[outline]];
            NSImage *outlineSymbol = [symbol imageWithSymbolConfiguration:outlineConfiguration];
            CGFloat radius = MAX(0.5, outlineWidth);
            for (NSInteger x = -1; x <= 1; x++) {
                for (NSInteger y = -1; y <= 1; y++) {
                    if (x == 0 && y == 0) continue;
                    [outlineSymbol drawInRect:NSOffsetRect(symbolRect, x * radius, y * radius)
                                     fromRect:NSZeroRect
                                    operation:NSCompositingOperationSourceOver
                                     fraction:1.0];
                }
            }
        }
        NSImageSymbolConfiguration *fillConfiguration =
            [NSImageSymbolConfiguration configurationWithPaletteColors:@[fill]];
        [[symbol imageWithSymbolConfiguration:fillConfiguration]
            drawInRect:symbolRect
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:1.0];
    } else {
        CGFloat halfStroke = outlineEnabled ? outlineWidth * 0.5 : 0;
        NSRect shapeRect = NSInsetRect(NSMakeRect(0, 0, cursorSize, cursorSize), halfStroke, halfStroke);
        CGFloat radius = MIN(MAX(QOLDouble(@"cursorCornerRadius", 11.0), 0.0), cursorSize * 0.5);
        NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:shapeRect xRadius:radius yRadius:radius];
        [fill setFill];
        [path fill];
        if (outlineEnabled) {
            [outline setStroke];
            path.lineWidth = outlineWidth;
            [path stroke];
        }
    }

    [context flushGraphics];
    [NSGraphicsContext restoreGraphicsState];
    CGImageRef image = bitmap.CGImage;
    return image ? CGImageRetain(image) : NULL;
}

static BOOL QOLRegisterArrow(NSArray *images, CGSize size, CGPoint hotSpot,
                             NSUInteger frameCount, CGFloat frameDuration, int *errorOut) {
    if (!QOLMainConnection || !QOLRegisterCursorImages || images.count == 0) return NO;
    int seed = 0;
    int error = QOLRegisterCursorImages(QOLMainConnection(), (char *)QOLArrowIdentifier.UTF8String,
                                        true, true, size, hotSpot, frameCount, frameDuration,
                                        (__bridge CFArrayRef)images, &seed);
    if (errorOut) *errorOut = error;
    return error == 0;
}

static void QOLApplyArrow(void) {
    int error = -1;
    BOOL enabled = QOLBool(@"cursorEnabled", YES);
    BOOL success = NO;
    if (!enabled) {
        success = QOLRegisterArrow(QOLNativeArrowImages, QOLNativeArrowSize, QOLNativeArrowHotSpot,
                                   QOLNativeArrowFrameCount, QOLNativeArrowFrameDuration, &error);
    } else {
        CGFloat cursorSize = MIN(MAX(QOLDouble(@"cursorSize", 22.0), 6.0), 64.0);
        NSMutableArray *images = [NSMutableArray arrayWithCapacity:2];
        for (NSNumber *scale in @[@1.0, @2.0]) {
            CGImageRef image = QOLRenderArrow(scale.doubleValue);
            if (image) [images addObject:CFBridgingRelease(image)];
        }
        NSString *style = QOLString(@"cursorShapeStyle", @"roundedRectangle");
        CGPoint hotSpot = [style isEqualToString:@"sfArrow"]
            ? CGPointMake(cursorSize * 0.18, cursorSize * 0.16)
            : CGPointMake(cursorSize * 0.5, cursorSize * 0.5);
        success = QOLRegisterArrow(images, CGSizeMake(cursorSize, cursorSize), hotSpot, 1, 0, &error);
    }
    [@{
        @"date": @([NSDate.date timeIntervalSince1970]),
        @"enabled": @(enabled),
        @"success": @(success),
        @"error": @(error),
        @"scope": @"arrow-only"
    } writeToFile:QOLCursorResultPath atomically:YES];
}

@interface QOLCursorGlobalController ()
- (void)settingsDidChange:(NSNotification *)notification;
@end

@implementation QOLCursorGlobalController

+ (instancetype)sharedController {
    static QOLCursorGlobalController *controller;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ controller = [QOLCursorGlobalController new]; });
    return controller;
}

+ (void)install {
    if (![NSProcessInfo.processInfo.processName isEqualToString:@"com.apple.dock.extra"]) return;
    QOLMainConnection = (QOLSLSMainConnectionIDFunction)dlsym(RTLD_DEFAULT, "SLSMainConnectionID");
    QOLCopyCursorImages = (QOLSLSCopyRegisteredCursorImagesFunction)dlsym(
        RTLD_DEFAULT, "SLSCopyRegisteredCursorImages"
    );
    QOLRegisterCursorImages = (QOLSLSRegisterCursorWithImagesFunction)dlsym(
        RTLD_DEFAULT, "SLSRegisterCursorWithImages"
    );
    if (!QOLMainConnection || !QOLCopyCursorImages || !QOLRegisterCursorImages) return;

    CGSize size = CGSizeZero;
    CGPoint hotSpot = CGPointZero;
    NSUInteger frameCount = 0;
    CGFloat frameDuration = 0;
    CFArrayRef images = NULL;
    int error = QOLCopyCursorImages(QOLMainConnection(), (char *)QOLArrowIdentifier.UTF8String,
                                    &size, &hotSpot, &frameCount, &frameDuration, &images);
    if (error != 0 || !images || CFArrayGetCount(images) == 0) {
        if (images) CFRelease(images);
        return;
    }
    QOLNativeArrowImages = CFBridgingRelease(images);
    QOLNativeArrowSize = size;
    QOLNativeArrowHotSpot = hotSpot;
    QOLNativeArrowFrameCount = frameCount;
    QOLNativeArrowFrameDuration = frameDuration;

    QOLCursorGlobalController *controller = self.sharedController;
    [NSDistributedNotificationCenter.defaultCenter addObserver:controller
                                                       selector:@selector(settingsDidChange:)
                                                           name:QOLSettingsDidChangeNotification
                                                         object:nil];
    QOLApplyArrow();
}

- (void)settingsDidChange:(NSNotification *)notification {
    QOLApplyArrow();
}

@end
