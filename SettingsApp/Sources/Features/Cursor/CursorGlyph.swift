import SwiftUI

struct CursorGlyph: View {
    let settings: QOLSettings

    var body: some View {
        if settings.cursorShapeStyle == .roundedRectangle {
            RoundedRectangle(cornerRadius: settings.cursorCornerRadius)
                .fill(settings.cursorFillColor.opacity(settings.cursorFillOpacity))
                .stroke(
                    settings.cursorOutlineEnabled
                        ? settings.cursorOutlineColor.opacity(settings.cursorOutlineOpacity)
                        : .clear,
                    lineWidth: settings.cursorOutlineWidth
                )
        } else {
            Image(systemName: "pointer.arrow.ipad")
                .resizable()
                .scaledToFit()
                .foregroundStyle(settings.cursorFillColor.opacity(settings.cursorFillOpacity))
                .shadow(
                    color: settings.cursorOutlineEnabled
                        ? settings.cursorOutlineColor.opacity(settings.cursorOutlineOpacity)
                        : .clear,
                    radius: settings.cursorOutlineWidth / 2
                )
        }
    }
}
