#import "QOLPreferences.h"

NSString *const QOLDefaultsSuite = @"com.omeriadon.QOL";
NSString *const QOLSettingsDidChangeNotification = @"com.omeriadon.QOL.settingsDidChange";
NSString *const QOLMusicPulsePreviewNotification = @"com.omeriadon.QOL.previewMusicPulse";

static NSString *const QOLCursorConfigurationPath =
    @"/private/var/ammonia/core/tweaks/.qol-cursor-config.plist";

NSUserDefaults *QOLDefaults(void) {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:QOLDefaultsSuite];
    [defaults synchronize];
    return defaults;
}

static id QOLValue(NSString *key) {
    id value = [QOLDefaults() objectForKey:key];
    if (value) return value;

    static NSDictionary<NSString *, NSString *> *configurationKeys;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        configurationKeys = @{
            @"cursorEnabled": @"enabled",
            @"cursorShapeStyle": @"shapeStyle",
            @"cursorFillColor": @"fillColor",
            @"cursorFillOpacity": @"fillOpacity",
            @"cursorOutlineEnabled": @"outlineEnabled",
            @"cursorOutlineColor": @"outlineColor",
            @"cursorOutlineOpacity": @"outlineOpacity",
            @"cursorOutlineWidth": @"outlineWidth",
            @"cursorSize": @"size",
            @"cursorCornerRadius": @"cornerRadius",
        };
    });
    NSString *configurationKey = configurationKeys[key];
    if (!configurationKey) return nil;
    NSDictionary *configuration =
        [NSDictionary dictionaryWithContentsOfFile:QOLCursorConfigurationPath];
    return configuration[configurationKey];
}

BOOL QOLBool(NSString *key, BOOL fallback) {
    id value = QOLValue(key);
    return value ? [value boolValue] : fallback;
}

double QOLDouble(NSString *key, double fallback) {
    id value = QOLValue(key);
    return value ? [value doubleValue] : fallback;
}

NSInteger QOLInteger(NSString *key, NSInteger fallback) {
    id value = QOLValue(key);
    return value ? [value integerValue] : fallback;
}

NSString *QOLString(NSString *key, NSString *fallback) {
    id value = QOLValue(key);
    return [value isKindOfClass:NSString.class] ? value : fallback;
}

NSData *QOLData(NSString *key) {
    id value = QOLValue(key);
    return [value isKindOfClass:NSData.class] ? value : nil;
}

NSColor *QOLColor(NSString *key, NSColor *fallback) {
    NSArray<NSString *> *components = [QOLString(key, @"") componentsSeparatedByString:@","];
    if (components.count != 3) return fallback;
    return [NSColor colorWithSRGBRed:components[0].doubleValue
                               green:components[1].doubleValue
                                blue:components[2].doubleValue
                               alpha:1.0];
}
