# QOL

> [!WARNING]
> Using this plugin requires Ammonia, which is a modern macOS tweak loader and code injection engine. Installing Ammonia requires disabling SIP and other security options, so only install this if you know what you are doing.1

QOL is a multi-feature quality-of-life tweak for macOS. It currently contains:

- Music Pulse: a fixed red border matching the Music Dock icon appears during Apple Music playback.
- Cursor: a system-wide WindowServer cursor replacement with configurable arrow style, size, corner radius, fill, opacity, and outline.
- Folder Look: injects into Finder and replaces the folder icons with an image you choose.
- Soft Scroll Edges: installs at application startup and redirects AppKit and SwiftUI hard or automatic scroll-edge effects to the soft style.

The tweak is organized by feature under `Sources/Tweak`. Its settings app is a separate SwiftUI Xcode project under `SettingsApp`. Ammonia receives Dock and ordinary-AppKit/Finder components. They remain one QOL product. A persistent user LaunchAgent registers cursor images from the active Aqua session using SkyLight, matching Mousecape's process model.

## Build

```sh
make
xcodebuild -project SettingsApp/QOLSettings.xcodeproj -scheme QOLSettings -configuration Release build
```

## Install the tweak

```sh
make deploy
```

The install target copies content-hashed components into Ammonia's tweak directory, rescans Ammonia, then restarts Dock. Content-hashed filenames prevent Ammonia from reusing a stale trust registration after a rebuild. Soft Scroll Edges installs when an AppKit application starts. The cursor component follows Mousecape's global SkyLight registration model: reset CoreCursor's cached table, repopulate the system cursor IDs, register the complete mapped set, and refresh the active Arrow. Settings changes reapply the set live.
