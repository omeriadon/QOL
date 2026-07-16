@import AppKit;
@import CoreImage;

#import <dlfcn.h>

#import "QOLCursorGlobalController.h"
#import "QOLPreferences.h"

typedef uint32_t (*QOLSLSMainConnectionIDFunction)(void);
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
typedef int (*QOLCoreCursorUnregisterAllFunction)(uint32_t connectionID);
typedef int (*QOLCoreCursorSetFunction)(uint32_t connectionID, int cursorID);

typedef NS_ENUM(NSInteger, QOLCursorArtworkKind) {
    QOLCursorArtworkSymbol,
    QOLCursorArtworkArrow,
    QOLCursorArtworkIBeam,
};

static NSString *const QOLCursorResultPath =
    @"/private/var/ammonia/core/tweaks/.qol-cursor-client-result.plist";

static QOLSLSMainConnectionIDFunction QOLMainConnection;
static QOLSLSRegisterCursorWithImagesFunction QOLRegisterCursorImages;
static QOLCoreCursorUnregisterAllFunction QOLCoreCursorUnregisterAll;
static QOLCoreCursorSetFunction QOLCoreCursorSet;

static NSColor *QOLResolvedColor(NSString *key, NSColor *fallback, NSString *opacityKey,
                                 double fallbackOpacity) {
    CGFloat opacity = MIN(MAX(QOLDouble(opacityKey, fallbackOpacity), 0.05), 1.0);
    return [QOLColor(key, fallback) colorWithAlphaComponent:opacity];
}

static void QOLDrawTintedSymbol(NSImage *symbol, NSColor *color, NSRect rect) {
    NSImageSymbolConfiguration *configuration =
        [NSImageSymbolConfiguration configurationWithPaletteColors:@[color]];
    [[symbol imageWithSymbolConfiguration:configuration]
        drawInRect:rect
          fromRect:NSZeroRect
         operation:NSCompositingOperationSourceOver
          fraction:1.0];
}

static NSImage *QOLExpandedSymbolMask(NSImage *symbol, NSRect symbolRect, CGFloat cursorSize,
                                      CGFloat outlineWidth) {
    static CIContext *context;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ context = [CIContext contextWithOptions:nil]; });

    CGFloat scale = 4.0;
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL
                    pixelsWide:MAX(1, (NSInteger)ceil(cursorSize * scale))
                    pixelsHigh:MAX(1, (NSInteger)ceil(cursorSize * scale))
                 bitsPerSample:8
               samplesPerPixel:4
                    hasAlpha:YES
                    isPlanar:NO
              colorSpaceName:NSCalibratedRGBColorSpace
                 bytesPerRow:0
                bitsPerPixel:0];
    bitmap.size = NSMakeSize(cursorSize, cursorSize);
    NSGraphicsContext *bitmapContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    if (!bitmapContext) return nil;

    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = bitmapContext;
    QOLDrawTintedSymbol(symbol, NSColor.blackColor, symbolRect);
    [bitmapContext flushGraphics];
    [NSGraphicsContext restoreGraphicsState];

    CIFilter *morphology = [CIFilter filterWithName:@"CIMorphologyMaximum"];
    [morphology setValue:[[CIImage alloc] initWithCGImage:bitmap.CGImage] forKey:kCIInputImageKey];
    [morphology setValue:@(MAX(1.0, ceil(outlineWidth * scale))) forKey:kCIInputRadiusKey];
    CIImage *output = morphology.outputImage;
    CGImageRef image = output ? [context createCGImage:output fromRect:output.extent] : NULL;
    if (!image) return nil;
    NSImage *result = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(cursorSize, cursorSize)];
    CGImageRelease(image);
    return result;
}

static CGImageRef QOLRenderCursor(NSString *symbolName, QOLCursorArtworkKind kind,
                                  CGFloat scale) CF_RETURNS_RETAINED {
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

    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = context;
    [NSColor.clearColor setFill];
    NSRectFill(NSMakeRect(0, 0, cursorSize, cursorSize));
    NSAffineTransform *skyLightOrientation = [NSAffineTransform transform];
    [skyLightOrientation translateXBy:cursorSize yBy:0];
    [skyLightOrientation scaleXBy:-1 yBy:1];
    [skyLightOrientation concat];

    if (kind == QOLCursorArtworkArrow &&
        [QOLString(@"cursorShapeStyle", @"roundedRectangle") isEqualToString:@"roundedRectangle"]) {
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
    } else if (kind == QOLCursorArtworkIBeam) {
        CGFloat width = MAX(2.0, cursorSize * 0.20);
        NSRect capsuleRect = NSMakeRect((cursorSize - width) * 0.5, cursorSize * 0.02,
                                        width, cursorSize * 0.96);
        NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:capsuleRect
                                                             xRadius:width * 0.5
                                                             yRadius:width * 0.5];
        [fill setFill];
        [path fill];
        if (outlineEnabled) {
            [outline setStroke];
            path.lineWidth = outlineWidth;
            [path stroke];
        }
    } else {
        NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:nil];
        if (!symbol && kind == QOLCursorArtworkArrow) {
            symbol = [NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil];
        }
        CGFloat inset = outlineEnabled ? MIN(outlineWidth * 1.5, cursorSize * 0.18) : 0;
        NSRect symbolRect = NSInsetRect(NSMakeRect(0, 0, cursorSize, cursorSize), inset, inset);
        if (outlineEnabled && symbol) {
            NSImage *mask = QOLExpandedSymbolMask(symbol, symbolRect, cursorSize, outlineWidth);
            [mask drawInRect:NSMakeRect(0, 0, cursorSize, cursorSize)
                    fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                     fraction:outline.alphaComponent];
        }
        if (symbol) QOLDrawTintedSymbol(symbol, fill, symbolRect);
    }

    [context flushGraphics];
    [NSGraphicsContext restoreGraphicsState];
    CGImageRef image = bitmap.CGImage;
    return image ? CGImageRetain(image) : NULL;
}

static NSArray<NSDictionary<NSString *, id> *> *QOLCursorDefinitions(void) {
    return @[
        @{ @"identifier": @"com.apple.coregraphics.Arrow", @"symbol": @"pointer.arrow.ipad",
           @"kind": @(QOLCursorArtworkArrow), @"tip": @YES },
        @{ @"identifier": @"com.apple.coregraphics.IBeam", @"symbol": @"",
           @"kind": @(QOLCursorArtworkIBeam), @"tip": @NO },
        @{ @"identifier": @"com.apple.coregraphics.IBeamXOR", @"symbol": @"",
           @"kind": @(QOLCursorArtworkIBeam), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.3", @"symbol": @"pointer.arrow.slash",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @YES },
        @{ @"identifier": @"com.apple.cursor.4", @"symbol": @"arrow.counterclockwise",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.13", @"symbol": @"arrow.up.left",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @YES },
        @{ @"identifier": @"com.apple.cursor.17", @"symbol": @"chevron.left",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.18", @"symbol": @"chevron.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.19", @"symbol": @"chevron.left.chevron.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.21", @"symbol": @"chevron.up",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.22", @"symbol": @"chevron.down",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.23", @"symbol": @"chevron.up.chevron.down",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.27", @"symbol": @"chevron.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.28", @"symbol": @"chevron.left.chevron.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.29", @"symbol": @"arrow.down.backward.and.arrow.up.forward",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.30", @"symbol": @"arrow.down.backward.and.arrow.up.forward",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.31", @"symbol": @"chevron.up",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.32", @"symbol": @"chevron.up.chevron.down",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.33", @"symbol": @"arrow.up.left.and.arrow.down.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.34", @"symbol": @"arrow.up.left.and.arrow.down.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.35", @"symbol": @"arrow.up.left.and.arrow.down.right",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.36", @"symbol": @"chevron.down",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.37", @"symbol": @"arrow.down.backward.and.arrow.up.forward",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
        @{ @"identifier": @"com.apple.cursor.38", @"symbol": @"chevron.left",
           @"kind": @(QOLCursorArtworkSymbol), @"tip": @NO },
    ];
}

static BOOL QOLRegisterDefinition(NSDictionary<NSString *, id> *definition, int *errorOut) {
    CGFloat cursorSize = MIN(MAX(QOLDouble(@"cursorSize", 22.0), 6.0), 64.0);
    NSMutableArray *images = [NSMutableArray arrayWithCapacity:2];
    for (NSNumber *scale in @[@1.0, @2.0]) {
        CGImageRef image = QOLRenderCursor(definition[@"symbol"],
                                           [definition[@"kind"] integerValue], scale.doubleValue);
        if (image) [images addObject:CFBridgingRelease(image)];
    }
    if (images.count == 0) return NO;
    CGPoint hotSpot = [definition[@"tip"] boolValue]
        ? CGPointMake(cursorSize * 0.18, cursorSize * 0.16)
        : CGPointMake(cursorSize * 0.5, cursorSize * 0.5);
    int seed = 0;
    int error = QOLRegisterCursorImages(
        QOLMainConnection(), (char *)[definition[@"identifier"] UTF8String], true, true,
        CGSizeMake(cursorSize, cursorSize), hotSpot, 1, 0,
        (__bridge CFArrayRef)images, &seed
    );
    if (errorOut) *errorOut = error;
    return error == 0;
}

static void QOLResetCoreCursorTable(uint32_t connectionID) {
    if (!QOLCoreCursorUnregisterAll || !QOLCoreCursorSet) return;
    QOLCoreCursorUnregisterAll(connectionID);
    for (int cursorID = 0; cursorID < 45; cursorID++) QOLCoreCursorSet(connectionID, cursorID);
}

static void QOLApplyCursors(void) {
    uint32_t connectionID = QOLMainConnection();
    QOLResetCoreCursorTable(connectionID);
    BOOL enabled = QOLBool(@"cursorEnabled", YES);
    NSMutableDictionary<NSString *, NSNumber *> *errors = [NSMutableDictionary dictionary];
    NSInteger successes = 0;
    if (enabled) {
        for (NSDictionary<NSString *, id> *definition in QOLCursorDefinitions()) {
            int error = -1;
            if (QOLRegisterDefinition(definition, &error)) successes += 1;
            errors[definition[@"identifier"]] = @(error);
        }
    }
    if (QOLCoreCursorSet) {
        for (int cursorID = 0; cursorID < 45; cursorID++) QOLCoreCursorSet(connectionID, cursorID);
        QOLCoreCursorSet(connectionID, 0);
    }
    [@{
        @"date": @([NSDate.date timeIntervalSince1970]),
        @"enabled": @(enabled),
        @"successCount": @(successes),
        @"expectedCount": @(QOLCursorDefinitions().count),
        @"errors": errors,
        @"coreResetAvailable": @(QOLCoreCursorUnregisterAll && QOLCoreCursorSet),
        @"scope": @"mapped-set"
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
    QOLMainConnection = (QOLSLSMainConnectionIDFunction)dlsym(RTLD_DEFAULT, "SLSMainConnectionID");
    QOLRegisterCursorImages = (QOLSLSRegisterCursorWithImagesFunction)dlsym(
        RTLD_DEFAULT, "SLSRegisterCursorWithImages"
    );
    QOLCoreCursorUnregisterAll = (QOLCoreCursorUnregisterAllFunction)dlsym(
        RTLD_DEFAULT, "CoreCursorUnregisterAll"
    );
    QOLCoreCursorSet = (QOLCoreCursorSetFunction)dlsym(RTLD_DEFAULT, "CoreCursorSet");
    if (!QOLMainConnection || !QOLRegisterCursorImages ||
        !QOLCoreCursorUnregisterAll || !QOLCoreCursorSet) return;

    QOLCursorGlobalController *controller = self.sharedController;
    [NSDistributedNotificationCenter.defaultCenter addObserver:controller
                                                       selector:@selector(settingsDidChange:)
                                                           name:QOLSettingsDidChangeNotification
                                                         object:nil];
    QOLApplyCursors();
}

- (void)settingsDidChange:(NSNotification *)notification {
    QOLApplyCursors();
}

@end
