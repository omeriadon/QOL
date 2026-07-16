import SwiftUI

struct CursorPreview: View {
    let settings: QOLSettings
    @State private var isHovering = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18)
                .fill(.quaternary)

            CursorGlyph(settings: settings)
                .frame(width: settings.cursorSize * 2.0, height: settings.cursorSize * 2.0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the custom arrow cursor")
        .onContinuousHover { phase in
            switch phase {
            case .active:
                isHovering = true
                CursorPreviewController.setCursor(for: settings)
            case .ended:
                isHovering = false
                CursorPreviewController.restoreCursor()
            }
        }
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
        if isHovering { CursorPreviewController.setCursor(for: settings) }
    }
}
