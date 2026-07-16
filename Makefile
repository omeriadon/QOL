SDKROOT := $(shell xcrun --show-sdk-path)
CC := xcrun clang
ARCHS := -arch arm64 -arch arm64e
DOCK_TARGET := build/libQOLDock.dylib
APPS_TARGET := build/libQOLAppKit.dylib
CURSOR_SERVER_TARGET := build/libQOLCursorServer.dylib
COMMON_SOURCE := Sources/Tweak/Common/QOLPreferences.m
DOCK_SOURCES := $(COMMON_SOURCE) Sources/Tweak/Common/QOLDockRuntime.m \
	Sources/Tweak/MusicPulse/QOLMusicPulseController.m
APPS_SOURCES := $(COMMON_SOURCE) Sources/Tweak/Common/QOLAppsRuntime.m \
	$(shell find Sources/Tweak/Cursor Sources/Tweak/SoftScrollEdges -name '*.m' -print)
CURSOR_SERVER_SOURCES := Sources/Tweak/CursorServer/QOLCursorServerRuntime.m

.PHONY: all clean sign install rescan restart deploy

all: $(DOCK_TARGET) $(APPS_TARGET) $(CURSOR_SERVER_TARGET)

$(DOCK_TARGET): $(DOCK_SOURCES)
	@mkdir -p build
	$(CC) -dynamiclib -fobjc-arc -fblocks -fmodules -O2 $(ARCHS) -isysroot "$(SDKROOT)" \
		-I Sources/Tweak/Common -I Sources/Tweak/MusicPulse \
		-I Sources/Tweak/Cursor -I Sources/Tweak/SoftScrollEdges \
		-framework Foundation -framework AppKit -framework QuartzCore \
		-install_name @rpath/libQOLDock.dylib -o $@ $(DOCK_SOURCES)

$(APPS_TARGET): $(APPS_SOURCES)
	@mkdir -p build
	$(CC) -dynamiclib -fobjc-arc -fblocks -fmodules -O2 $(ARCHS) -isysroot "$(SDKROOT)" \
		-I Sources/Tweak/Common -I Sources/Tweak/Cursor -I Sources/Tweak/SoftScrollEdges \
		-framework Foundation -framework AppKit -framework QuartzCore \
		-install_name @rpath/libQOLAppKit.dylib -o $@ $(APPS_SOURCES)

$(CURSOR_SERVER_TARGET): $(CURSOR_SERVER_SOURCES)
	@mkdir -p build
	$(CC) -dynamiclib -fobjc-arc -fblocks -fmodules -O2 $(ARCHS) -isysroot "$(SDKROOT)" \
		-framework Foundation -framework CoreGraphics \
		-install_name @rpath/libQOLCursorServer.dylib -o $@ $(CURSOR_SERVER_SOURCES)

clean:
	rm -rf build

sign: $(DOCK_TARGET) $(APPS_TARGET) $(CURSOR_SERVER_TARGET)
	codesign --force --sign - $(DOCK_TARGET)
	codesign --force --sign - $(APPS_TARGET)
	codesign --force --sign - $(CURSOR_SERVER_TARGET)

install: sign
	rm -f /private/var/ammonia/core/tweaks/libQOL.dylib /private/var/ammonia/core/tweaks/libQOL.dylib.blacklist \
		/private/var/ammonia/core/tweaks/libQOLApps.dylib /private/var/ammonia/core/tweaks/libQOLApps.dylib.blacklist \
		/private/var/ammonia/core/tweaks/libQOLDock.dylib /private/var/ammonia/core/tweaks/libQOLDock.dylib.whitelist \
		/private/var/ammonia/core/tweaks/libQOLAppKit.dylib /private/var/ammonia/core/tweaks/libQOLAppKit.dylib.blacklist
	rm -f /private/var/ammonia/core/tweaks/libQOLCursorServer.dylib /private/var/ammonia/core/tweaks/libQOLCursorServer.dylib.whitelist
	rm -f /private/var/ammonia/core/tweaks/libQOLDock-*.dylib /private/var/ammonia/core/tweaks/libQOLDock-*.dylib.whitelist \
		/private/var/ammonia/core/tweaks/libQOLAppKit-*.dylib /private/var/ammonia/core/tweaks/libQOLAppKit-*.dylib.blacklist
	rm -f /private/var/ammonia/core/tweaks/libQOLCursorServer-*.dylib /private/var/ammonia/core/tweaks/libQOLCursorServer-*.dylib.whitelist
	@dock_hash=$$(shasum -a 256 $(DOCK_TARGET) | cut -c1-12); \
		cp $(DOCK_TARGET) /private/var/ammonia/core/tweaks/libQOLDock-$$dock_hash.dylib; \
		cp libQOLDock.dylib.whitelist /private/var/ammonia/core/tweaks/libQOLDock-$$dock_hash.dylib.whitelist
	@app_hash=$$(shasum -a 256 $(APPS_TARGET) | cut -c1-12); \
		cp $(APPS_TARGET) /private/var/ammonia/core/tweaks/libQOLAppKit-$$app_hash.dylib; \
		cp libQOLAppKit.dylib.blacklist /private/var/ammonia/core/tweaks/libQOLAppKit-$$app_hash.dylib.blacklist
	@cursor_hash=$$(shasum -a 256 $(CURSOR_SERVER_TARGET) | cut -c1-12); \
		cp $(CURSOR_SERVER_TARGET) /private/var/ammonia/core/tweaks/libQOLCursorServer-$$cursor_hash.dylib; \
		cp libQOLCursorServer.dylib.whitelist /private/var/ammonia/core/tweaks/libQOLCursorServer-$$cursor_hash.dylib.whitelist

restart:
	killall Dock || true

rescan:
	launchctl kickstart -k system/com.bedtime.ammonia

deploy: install rescan restart
