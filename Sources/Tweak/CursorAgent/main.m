@import AppKit;

#import "QOLCursorGlobalController.h"

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplicationLoad();
        [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyProhibited];
        [QOLCursorGlobalController install];
        CFRunLoopRun();
    }
    return 0;
}
