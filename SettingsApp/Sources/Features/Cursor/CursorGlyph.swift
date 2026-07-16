import SwiftUI

struct CursorGlyph: View {
    let settings: QOLSettings
    let artwork: CursorArtwork

    var body: some View {
        Image(nsImage: CursorArtworkRenderer.image(for: settings, artwork: artwork))
            .resizable()
            .interpolation(.high)
            .scaledToFit()
    }
}
