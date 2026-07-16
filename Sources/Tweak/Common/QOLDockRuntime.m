@import Foundation;

#import "QOLMusicPulseController.h"
#import "QOLCursorGlobalController.h"

@interface QOLDockRuntime : NSObject
@end

@implementation QOLDockRuntime

+ (void)load {
    dispatch_async(dispatch_get_main_queue(), ^{
        [QOLMusicPulseController install];
        [QOLCursorGlobalController install];
    });
}

@end
