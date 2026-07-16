import SwiftUI

struct CursorPreviewItem: View {
    let settings: QOLSettings
    let artwork: CursorArtwork

    var body: some View {
        VStack(spacing: 5) {
            CursorGlyph(settings: settings, artwork: artwork)
                .frame(width: 42, height: 42)
            Text(artwork.title)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the \(artwork.title.lowercased()) cursor")
    }
}
