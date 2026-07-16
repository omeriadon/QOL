import AppKit

@MainActor
enum CursorPreviewController {
    static func setCursor(for settings: QOLSettings, artwork: CursorArtwork = .arrow) {
        let image = CursorArtworkRenderer.image(for: settings, artwork: artwork)
        let hotSpot = CursorArtworkRenderer.hotSpot(for: settings, artwork: artwork)
        NSCursor(image: image, hotSpot: hotSpot).set()
    }

    static func restoreCursor() {
        NSCursor.arrow.set()
    }
}
