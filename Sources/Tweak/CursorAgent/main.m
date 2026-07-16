@import AppKit;

#import "QOLCursorGlobalController.h"

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplicationLoad();
        [QOLCursorGlobalController install];
        CFRunLoopRun();
    }
    return 0;
}
