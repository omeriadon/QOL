import AppKit
import SwiftUI

@MainActor
enum CursorPreviewController {
    static func setCursor(for settings: QOLSettings) {
        let size = settings.cursorSize
        let renderer = ImageRenderer(
            content: CursorGlyph(settings: settings)
                .frame(width: size, height: size)
        )
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        guard let image = renderer.nsImage else { return }
        let hotSpot = settings.cursorShapeStyle == .sfArrow
            ? NSPoint(x: size * 0.18, y: size * 0.16)
            : NSPoint(x: size * 0.5, y: size * 0.5)
        NSCursor(image: image, hotSpot: hotSpot).set()
    }

    static func restoreCursor() {
        NSCursor.arrow.set()
    }
}
