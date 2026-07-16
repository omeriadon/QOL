import AppKit

@MainActor
enum CursorPreviewController {
    static func setCursor(for settings: QOLSettings) {
        let image = CursorArtworkRenderer.image(for: settings, artwork: .arrow)
        let hotSpot = CursorArtworkRenderer.hotSpot(for: settings, artwork: .arrow)
        NSCursor(image: image, hotSpot: hotSpot).set()
    }

    static func restoreCursor() {
        NSCursor.arrow.set()
    }
}
