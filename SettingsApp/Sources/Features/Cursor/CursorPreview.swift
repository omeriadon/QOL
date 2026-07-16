import SwiftUI

struct CursorPreview: View {
    let settings: QOLSettings
    @State private var hoveredArtwork: CursorArtwork?

    var body: some View {
        VStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 18)
                .fill(.quaternary)
                .overlay {
                    CursorGlyph(settings: settings, artwork: .arrow)
                        .frame(width: settings.cursorSize * 2.0, height: settings.cursorSize * 2.0)
                }
                .frame(height: 94)
                .onContinuousHover { phase in
                    updateCursor(for: .arrow, phase: phase)
                }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 8)], spacing: 10) {
                ForEach(CursorArtwork.allCases) { artwork in
                    CursorPreviewItem(settings: settings, artwork: artwork, onHover: updateCursor)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the custom cursor set")
        .onChange(of: settings.cursorShapeStyle) { updateHoveredCursor() }
        .onChange(of: settings.cursorSize) { updateHoveredCursor() }
        .onChange(of: settings.cursorFillColor) { updateHoveredCursor() }
        .onChange(of: settings.cursorFillOpacity) { updateHoveredCursor() }
        .onChange(of: settings.cursorOutlineEnabled) { updateHoveredCursor() }
        .onChange(of: settings.cursorOutlineColor) { updateHoveredCursor() }
        .onChange(of: settings.cursorOutlineOpacity) { updateHoveredCursor() }
        .onChange(of: settings.cursorOutlineWidth) { updateHoveredCursor() }
        .onChange(of: settings.cursorCornerRadius) { updateHoveredCursor() }
    }

    private func updateHoveredCursor() {
        if let hoveredArtwork { CursorPreviewController.setCursor(for: settings, artwork: hoveredArtwork) }
    }

    private func updateCursor(for artwork: CursorArtwork, phase: HoverPhase) {
        switch phase {
        case .active:
            hoveredArtwork = artwork
            CursorPreviewController.setCursor(for: settings, artwork: artwork)
        case .ended:
            hoveredArtwork = nil
            CursorPreviewController.restoreCursor()
        }
    }
}
