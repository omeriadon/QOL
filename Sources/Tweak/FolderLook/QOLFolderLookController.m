@import AppKit;

#import <objc/runtime.h>

#import "QOLFolderLookController.h"

static NSString *const QOLFolderArtworkPath =
    @"/private/var/ammonia/core/tweaks/QOLFolderLook.png";

static NSImage *(*QOLOriginalGenericFolderImage)(id, SEL, CGSize, CGFloat);

static NSImage *QOLFolderArtwork(CGSize size) {
    static NSImage *sourceImage;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sourceImage = [[NSImage alloc] initWithContentsOfFile:QOLFolderArtworkPath];
    });
    if (!sourceImage) return nil;
    NSImage *image = [sourceImage copy];
    image.size = NSMakeSize(size.width, size.height);
    return image;
}

static NSImage *QOLGenericFolderImage(id self, SEL selector, CGSize size, CGFloat scale) {
    return QOLFolderArtwork(size) ?: QOLOriginalGenericFolderImage(self, selector, size, scale);
}

@implementation QOLFolderLookController

+ (void)install {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class genericFolderIcon = NSClassFromString(@"ISGenericFolderIcon");
        SEL selector = @selector(imageForSize:scale:);
        Method inheritedMethod = class_getInstanceMethod(genericFolderIcon, selector);
        if (!genericFolderIcon || !inheritedMethod) return;

        QOLOriginalGenericFolderImage = (NSImage *(*)(id, SEL, CGSize, CGFloat))
            method_getImplementation(inheritedMethod);
        class_addMethod(genericFolderIcon, selector, (IMP)QOLGenericFolderImage,
                        method_getTypeEncoding(inheritedMethod));
    });
}

@end
