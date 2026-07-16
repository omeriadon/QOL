#import <CoreFoundation/CoreFoundation.h>
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <sys/stat.h>

static NSString *const QOLCursorDirectory = @"/private/var/ammonia/core/tweaks";
static NSString *const QOLCursorDisabledPath = @"/private/var/ammonia/core/tweaks/.qol-cursor-disabled";
static NSString *const QOLCursorStatePath = @"/private/var/ammonia/core/tweaks/.qol-cursor-startup.plist";
static NSString *const QOLCursorLogPath = @"/private/var/ammonia/core/tweaks/.qol-cursor-diagnostic.log";

static void QOLAppendDiagnostic(NSString *event, NSDictionary<NSString *, id> *details) {
    NSMutableDictionary<NSString *, id> *record = [NSMutableDictionary dictionaryWithDictionary:details ?: @{}];
    record[@"event"] = event;
    record[@"date"] = @([NSDate.date timeIntervalSince1970]);
    record[@"pid"] = @(NSProcessInfo.processInfo.processIdentifier);
    NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:nil];
    if (!data) return;
    NSMutableData *line = [data mutableCopy];
    [line appendBytes:"\n" length:1];
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:QOLCursorLogPath];
    if (!handle) {
        [line writeToFile:QOLCursorLogPath atomically:YES];
        chmod(QOLCursorLogPath.fileSystemRepresentation, 0644);
        return;
    }
    @try {
        [handle seekToEndOfFile];
        [handle writeData:line];
        [handle closeFile];
    } @catch (__unused NSException *exception) {}
}

static BOOL QOLPassesStartupGuard(void) {
    NSFileManager *manager = NSFileManager.defaultManager;
    if ([manager fileExistsAtPath:QOLCursorDisabledPath]) {
        QOLAppendDiagnostic(@"disabled-by-sentinel", @{});
        return NO;
    }

    NSDictionary *oldState = [NSDictionary dictionaryWithContentsOfFile:QOLCursorStatePath] ?: @{};
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSTimeInterval firstStart = [oldState[@"firstStart"] doubleValue];
    NSInteger count = [oldState[@"count"] integerValue];
    if (firstStart <= 0 || now - firstStart > 60) {
        firstStart = now;
        count = 0;
    }
    count += 1;
    [@{ @"firstStart": @(firstStart), @"count": @(count) } writeToFile:QOLCursorStatePath atomically:YES];
    chmod(QOLCursorStatePath.fileSystemRepresentation, 0644);
    if (count >= 3) {
        [@"WindowServer startup guard tripped. Delete this file to retry.\n"
            writeToFile:QOLCursorDisabledPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        chmod(QOLCursorDisabledPath.fileSystemRepresentation, 0644);
        QOLAppendDiagnostic(@"startup-guard-tripped", @{ @"count": @(count) });
        return NO;
    }
    return YES;
}

static NSDictionary<NSString *, id> *QOLSymbolDiagnostics(void) {
    NSArray<NSString *> *names = @[
        @"_CGXRegisterCursorImages",
        @"SLSRegisterCursorWithData",
        @"SLSRegisterCursorWithData2",
        @"SLSRegisterCursorWithImage",
        @"SLSRegisterCursorWithImages",
        @"SLSRegisterCursorWithImages2",
        @"SLSSetRegisteredCursor",
        @"SLSSetSystemDefinedCursor",
        @"SLSSetSystemDefinedCursorWithSeed"
    ];
    NSMutableDictionary<NSString *, id> *result = [NSMutableDictionary dictionary];
    for (NSString *name in names) {
        result[name] = @(dlsym(RTLD_DEFAULT, name.UTF8String) != NULL);
    }
    return result;
}

__attribute__((constructor)) static void QOLCursorServerLoad(void) {
    @autoreleasepool {
        if (![NSProcessInfo.processInfo.processName isEqualToString:@"WindowServer"]) return;
        if (!QOLPassesStartupGuard()) return;
        NSDictionary *configuration = [NSDictionary dictionaryWithContentsOfFile:
            [QOLCursorDirectory stringByAppendingPathComponent:@".qol-cursor-config.plist"]] ?: @{};
        QOLAppendDiagnostic(@"diagnostic-loaded", @{
            @"symbols": QOLSymbolDiagnostics(),
            @"configurationReadable": @([configuration count] > 0),
            @"diagnosticOnly": @YES
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC),
                       dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            [NSFileManager.defaultManager removeItemAtPath:QOLCursorStatePath error:nil];
            QOLAppendDiagnostic(@"stable", @{});
        });
    }
}
