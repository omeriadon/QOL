@import AppKit;
@import CoreImage;

#import <objc/message.h>
#import <objc/runtime.h>

#import "QOLCursorController.h"
#import "QOLPreferences.h"

static NSMutableDictionary<NSString *, NSValue *> *QOLOriginalFactories;
static NSMutableDictionary<NSString *, NSCursor *> *QOLCursorCache;
static NSMapTable<NSCursor *, NSDictionary<NSString *, id> *> *QOLNativeCursorMap;
static void (*QOLOriginalCursorSet)(id, SEL);
static void (*QOLOriginalCursorPush)(id, SEL);
static void (*QOLOriginalClearOverrideAndSetArrow)(id, SEL);

static Method QOLDirectClassMethod(Class cls, SEL selector) {
    Class metaClass = object_getClass(cls);
    unsigned int count = 0;
    Method *methods = class_copyMethodList(metaClass, &count);
    Method result = NULL;
    for (unsigned int index = 0; index < count; index++) {
        if (method_getName(methods[index]) == selector) {
            result = methods[index];
            break;
        }
    }
    free(methods);
    return result;
}

static NSDictionary<NSString *, NSDictionary<NSString *, id> *> *QOLSelectorDefinitions(void) {
    static NSDictionary *definitions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableDictionary *map = [NSMutableDictionary dictionary];
        void (^add)(NSArray<NSString *> *, NSString *, NSString *, BOOL) =
            ^(NSArray<NSString *> *selectors, NSString *symbol, NSString *kind, BOOL tip) {
                NSDictionary *definition = @{ @"symbol": symbol, @"kind": kind, @"tip": @(tip) };
                for (NSString *selector in selectors) map[selector] = definition;
            };
        add(@[@"arrowCursor"], @"pointer.arrow.ipad", @"arrow", YES);
        add(@[@"IBeamCursor", @"IBeamCursorForVerticalLayout"], @"", @"ibeam", NO);
        add(@[@"pointingHandCursor", @"_handCursor"], @"arrow.up.left", @"symbol", YES);
        add(@[@"operationNotAllowedCursor"], @"pointer.arrow.slash", @"symbol", YES);
        add(@[@"busyButClickableCursor", @"_waitCursor"], @"arrow.counterclockwise", @"symbol", NO);
        add(@[@"resizeLeftCursor", @"_resizeLeftCursor", @"_windowResizeWestCursor"],
            @"chevron.left", @"symbol", NO);
        add(@[@"resizeRightCursor", @"_resizeRightCursor", @"_windowResizeEastCursor"],
            @"chevron.right", @"symbol", NO);
        add(@[@"resizeLeftRightCursor", @"_resizeLeftRightCursor", @"_horizontalResizeCursor",
              @"_windowResizeEastWestCursor"], @"chevron.left.chevron.right", @"symbol", NO);
        add(@[@"resizeUpCursor", @"_windowResizeNorthCursor"], @"chevron.up", @"symbol", NO);
        add(@[@"resizeDownCursor", @"_windowResizeSouthCursor"], @"chevron.down", @"symbol", NO);
        add(@[@"resizeUpDownCursor", @"_verticalResizeCursor", @"_windowResizeNorthSouthCursor"],
            @"chevron.up.chevron.down", @"symbol", NO);
        add(@[@"_topLeftResizeCursor", @"_bottomRightResizeCursor",
              @"_windowResizeNorthWestCursor", @"_windowResizeSouthEastCursor",
              @"_windowResizeNorthWestSouthEastCursor"],
            @"arrow.up.left.and.arrow.down.right", @"symbol", NO);
        add(@[@"_topRightResizeCursor", @"_bottomLeftResizeCursor",
              @"_windowResizeNorthEastCursor", @"_windowResizeSouthWestCursor",
              @"_windowResizeNorthEastSouthWestCursor"],
            @"arrow.down.backward.and.arrow.up.forward", @"symbol", NO);
        add(@[@"_moveCursor", @"_genericDragCursor"],
            @"arrow.up.and.down.and.arrow.left.and.right", @"symbol", NO);
        definitions = [map copy];
    });
    return definitions;
}

static NSDictionary<NSString *, id> *QOLDefinitionForCoreCursor(NSInteger cursorID) {
    NSString *selector = nil;
    switch (cursorID) {
        case 0: selector = @"arrowCursor"; break;
        case 1: case 2: selector = @"IBeamCursor"; break;
        case 5: selector = @"_moveCursor"; break;
        case 6: selector = @"arrowCursor"; break;
        case 7: selector = @"_waitCursor"; break;
        case 13: selector = @"pointingHandCursor"; break;
        case 17: case 38: selector = @"resizeLeftCursor"; break;
        case 18: case 27: selector = @"resizeRightCursor"; break;
        case 19: case 28: selector = @"resizeLeftRightCursor"; break;
        case 21: case 31: selector = @"resizeUpCursor"; break;
        case 22: case 36: selector = @"resizeDownCursor"; break;
        case 23: case 32: selector = @"resizeUpDownCursor"; break;
        case 29: case 30: case 37: selector = @"_topRightResizeCursor"; break;
        case 33: case 34: case 35: selector = @"_topLeftResizeCursor"; break;
        case 39: selector = @"_moveCursor"; break;
        default: break;
    }
    return selector ? QOLSelectorDefinitions()[selector] : nil;
}

static NSColor *QOLCursorColor(NSString *key, NSColor *fallback, NSString *opacityKey,
                               double fallbackOpacity) {
    CGFloat opacity = MIN(MAX(QOLDouble(opacityKey, fallbackOpacity), 0.05), 1.0);
    return [QOLColor(key, fallback) colorWithAlphaComponent:opacity];
}

static void QOLDrawSymbol(NSImage *symbol, NSColor *color, NSRect rect) {
    NSImageSymbolConfiguration *configuration =
        [NSImageSymbolConfiguration configurationWithPaletteColors:@[color]];
    [[symbol imageWithSymbolConfiguration:configuration]
        drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
}

static NSImage *QOLExpandedSymbolMask(NSImage *symbol, NSRect symbolRect, CGFloat canvasSize,
                                      CGFloat outlineWidth) {
    static CIContext *context;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ context = [CIContext contextWithOptions:nil]; });

    CGFloat scale = 4.0;
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL
                    pixelsWide:MAX(1, (NSInteger)ceil(canvasSize * scale))
                    pixelsHigh:MAX(1, (NSInteger)ceil(canvasSize * scale))
                 bitsPerSample:8
               samplesPerPixel:4
                    hasAlpha:YES
                    isPlanar:NO
              colorSpaceName:NSCalibratedRGBColorSpace
                 bytesPerRow:0
                bitsPerPixel:0];
    bitmap.size = NSMakeSize(canvasSize, canvasSize);
    NSGraphicsContext *bitmapContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    if (!bitmapContext) return nil;

    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = bitmapContext;
    QOLDrawSymbol(symbol, NSColor.blackColor, symbolRect);
    [bitmapContext flushGraphics];
    [NSGraphicsContext restoreGraphicsState];

    CIFilter *morphology = [CIFilter filterWithName:@"CIMorphologyMaximum"];
    [morphology setValue:[[CIImage alloc] initWithCGImage:bitmap.CGImage] forKey:kCIInputImageKey];
    [morphology setValue:@(MAX(1.0, ceil(outlineWidth * scale))) forKey:kCIInputRadiusKey];
    CIImage *output = morphology.outputImage;
    CGImageRef image = output ? [context createCGImage:output fromRect:output.extent] : NULL;
    if (!image) return nil;
    NSImage *result = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(canvasSize, canvasSize)];
    CGImageRelease(image);
    return result;
}

static NSCursor *QOLBuildCursor(NSDictionary<NSString *, id> *definition) {
    CGFloat size = MIN(MAX(QOLDouble(@"cursorSize", 22.0), 6.0), 64.0);
    BOOL outlineEnabled = QOLBool(@"cursorOutlineEnabled", YES);
    CGFloat outlineWidth = MIN(MAX(QOLDouble(@"cursorOutlineWidth", 1.5), 0.5), 5.0);
    CGFloat padding = outlineEnabled ? ceil(outlineWidth * 1.5) : 0;
    CGFloat canvasSize = size + padding * 2;
    NSColor *fill = QOLCursorColor(@"cursorFillColor", NSColor.blackColor,
                                   @"cursorFillOpacity", 1.0);
    NSColor *outline = QOLCursorColor(@"cursorOutlineColor", NSColor.whiteColor,
                                      @"cursorOutlineOpacity", 0.92);
    NSString *kind = definition[@"kind"];

    NSImage *image = [NSImage imageWithSize:NSMakeSize(canvasSize, canvasSize)
                                    flipped:NO
                             drawingHandler:^BOOL(NSRect destinationRect) {
        NSRect contentRect = NSInsetRect(destinationRect, padding, padding);
        if ([kind isEqualToString:@"arrow"] &&
            [QOLString(@"cursorShapeStyle", @"roundedRectangle") isEqualToString:@"roundedRectangle"]) {
            CGFloat radius = MIN(MAX(QOLDouble(@"cursorCornerRadius", 11.0), 0.0), size * 0.5);
            NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:contentRect
                                                                 xRadius:radius yRadius:radius];
            [fill setFill];
            [path fill];
            if (outlineEnabled) {
                [outline setStroke];
                path.lineWidth = outlineWidth;
                [path stroke];
            }
            return YES;
        }
        if ([kind isEqualToString:@"ibeam"]) {
            CGFloat width = MAX(2.0, size * 0.20);
            NSRect capsule = NSMakeRect(NSMidX(contentRect) - width * 0.5,
                                        NSMinY(contentRect) + size * 0.02,
                                        width, size * 0.96);
            NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:capsule
                                                                 xRadius:width * 0.5 yRadius:width * 0.5];
            [fill setFill];
            [path fill];
            if (outlineEnabled) {
                [outline setStroke];
                path.lineWidth = outlineWidth;
                [path stroke];
            }
            return YES;
        }

        NSString *symbolName = definition[@"symbol"];
        NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:nil];
        if (!symbol && [kind isEqualToString:@"arrow"]) {
            symbol = [NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:nil];
        }
        if (!symbol) {
            symbol = [NSImage imageWithSystemSymbolName:@"arrow.up.left" accessibilityDescription:nil];
        }
        if (outlineEnabled) {
            NSImage *mask = QOLExpandedSymbolMask(symbol, contentRect, canvasSize, outlineWidth);
            [mask drawInRect:destinationRect fromRect:NSZeroRect
                    operation:NSCompositingOperationSourceOver fraction:outline.alphaComponent];
        }
        QOLDrawSymbol(symbol, fill, contentRect);
        return YES;
    }];
    BOOL tip = [definition[@"tip"] boolValue];
    NSPoint hotSpot = tip
        ? NSMakePoint(padding + size * 0.18, padding + size * 0.16)
        : NSMakePoint(canvasSize * 0.5, canvasSize * 0.5);
    return [[NSCursor alloc] initWithImage:image hotSpot:hotSpot];
}

static NSCursor *QOLCursorForDefinition(NSDictionary<NSString *, id> *definition) {
    if (!definition) return nil;
    NSString *key = [NSString stringWithFormat:@"%@|%@|%@", definition[@"kind"],
                     definition[@"symbol"], definition[@"tip"]];
    NSCursor *cursor = QOLCursorCache[key];
    if (!cursor) {
        cursor = QOLBuildCursor(definition);
        if (cursor) QOLCursorCache[key] = cursor;
    }
    return cursor;
}

static NSCursor *QOLCursorFactory(id self, SEL selector) {
    NSValue *originalValue = QOLOriginalFactories[NSStringFromSelector(selector)];
    NSCursor *(*original)(id, SEL) = originalValue.pointerValue;
    if (!QOLBool(@"cursorEnabled", YES)) return original ? original(self, selector) : nil;
    return QOLCursorForDefinition(QOLSelectorDefinitions()[NSStringFromSelector(selector)])
        ?: (original ? original(self, selector) : nil);
}

static NSCursor *QOLResolvedCursor(NSCursor *cursor) {
    if (!QOLBool(@"cursorEnabled", YES) || !cursor) return cursor;
    NSDictionary<NSString *, id> *nativeDefinition = [QOLNativeCursorMap objectForKey:cursor];
    NSCursor *mapped = QOLCursorForDefinition(nativeDefinition);
    if (mapped) return mapped;
    SEL coreTypeSelector = NSSelectorFromString(@"_coreCursorType");
    if ([cursor respondsToSelector:coreTypeSelector]) {
        @try {
            NSInteger coreType = ((NSInteger (*)(id, SEL))objc_msgSend)(cursor, coreTypeSelector);
            mapped = QOLCursorForDefinition(QOLDefinitionForCoreCursor(coreType));
        } @catch (__unused NSException *exception) {}
    }
    return mapped ?: cursor;
}

static void QOLCursorSet(id self, SEL selector) {
    if (QOLOriginalCursorSet) QOLOriginalCursorSet(QOLResolvedCursor(self), selector);
}

static void QOLCursorPush(id self, SEL selector) {
    if (QOLOriginalCursorPush) QOLOriginalCursorPush(QOLResolvedCursor(self), selector);
}

static void QOLClearOverrideAndSetArrow(id self, SEL selector) {
    if (QOLOriginalClearOverrideAndSetArrow) QOLOriginalClearOverrideAndSetArrow(self, selector);
    if (QOLBool(@"cursorEnabled", YES)) [QOLCursorFactory(NSCursor.class, @selector(arrowCursor)) set];
}

@interface QOLCursorController ()
- (void)settingsDidChange:(NSNotification *)notification;
@end

@implementation QOLCursorController

+ (instancetype)sharedController {
    static QOLCursorController *controller;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ controller = [QOLCursorController new]; });
    return controller;
}

+ (void)install {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        QOLOriginalFactories = [NSMutableDictionary dictionary];
        QOLCursorCache = [NSMutableDictionary dictionary];
        QOLNativeCursorMap = [NSMapTable strongToStrongObjectsMapTable];

        [QOLSelectorDefinitions() enumerateKeysAndObjectsUsingBlock:
            ^(NSString *selectorName, NSDictionary<NSString *, id> *definition, BOOL *stop) {
                SEL selector = NSSelectorFromString(selectorName);
                Method method = QOLDirectClassMethod(NSCursor.class, selector);
                if (!method) return;
                IMP original = method_getImplementation(method);
                QOLOriginalFactories[selectorName] = [NSValue valueWithPointer:original];
                NSCursor *native = nil;
                @try {
                    native = ((NSCursor *(*)(id, SEL))original)(NSCursor.class, selector);
                } @catch (__unused NSException *exception) {}
                if (native) [QOLNativeCursorMap setObject:definition forKey:native];
                method_setImplementation(method, (IMP)QOLCursorFactory);
            }];

        Method setMethod = class_getInstanceMethod(NSCursor.class, @selector(set));
        if (setMethod) QOLOriginalCursorSet = (void (*)(id, SEL))method_setImplementation(setMethod, (IMP)QOLCursorSet);
        Method pushMethod = class_getInstanceMethod(NSCursor.class, @selector(push));
        if (pushMethod) QOLOriginalCursorPush = (void (*)(id, SEL))method_setImplementation(pushMethod, (IMP)QOLCursorPush);
        Method clearMethod = class_getClassMethod(NSCursor.class, NSSelectorFromString(@"_clearOverrideCursorAndSetArrow"));
        if (clearMethod) QOLOriginalClearOverrideAndSetArrow = (void (*)(id, SEL))method_setImplementation(
            clearMethod, (IMP)QOLClearOverrideAndSetArrow
        );

        QOLCursorController *controller = self.sharedController;
        [NSDistributedNotificationCenter.defaultCenter addObserver:controller
                                                           selector:@selector(settingsDidChange:)
                                                               name:QOLSettingsDidChangeNotification
                                                             object:nil];
        [QOLDefaults() setObject:NSDate.date forKey:@"cursorInstalledDate"];
        [QOLCursorFactory(NSCursor.class, @selector(arrowCursor)) set];
    });
}

- (void)settingsDidChange:(NSNotification *)notification {
    [QOLCursorCache removeAllObjects];
    for (NSWindow *window in NSApp.windows) {
        if (window.contentView) [window invalidateCursorRectsForView:window.contentView];
    }
    [QOLCursorFactory(NSCursor.class, @selector(arrowCursor)) set];
}

@end
