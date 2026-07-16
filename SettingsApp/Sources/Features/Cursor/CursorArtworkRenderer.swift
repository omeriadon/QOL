import AppKit
import SwiftUI

@MainActor
enum CursorArtworkRenderer {
    static func canvasSize(for settings: QOLSettings) -> CGFloat {
        let padding = settings.cursorOutlineEnabled
            ? ceil(settings.cursorOutlineWidth * 1.5)
            : 0
        return settings.cursorSize + padding * 2
    }

    static func hotSpot(for settings: QOLSettings, artwork: CursorArtwork) -> NSPoint {
        let padding = settings.cursorOutlineEnabled
            ? ceil(settings.cursorOutlineWidth * 1.5)
            : 0
        let size = settings.cursorSize
        return artwork == .arrow
            ? NSPoint(x: padding + size * 0.18, y: padding + size * 0.16)
            : NSPoint(x: canvasSize(for: settings) * 0.5, y: canvasSize(for: settings) * 0.5)
    }

    static func image(for settings: QOLSettings, artwork: CursorArtwork) -> NSImage {
        let size = settings.cursorSize
        let outlineWidth = settings.cursorOutlineWidth
        let padding = settings.cursorOutlineEnabled ? ceil(outlineWidth * 1.5) : 0
        let canvasSize = size + padding * 2
        let fill = color(settings.cursorFillColor, opacity: settings.cursorFillOpacity, fallback: .black)
        let outline = color(settings.cursorOutlineColor, opacity: settings.cursorOutlineOpacity, fallback: .white)

        return NSImage(size: NSSize(width: canvasSize, height: canvasSize), flipped: true) { rect in
            let contentRect = rect.insetBy(dx: padding, dy: padding)
            if artwork == .arrow && settings.cursorShapeStyle == .roundedRectangle {
                let radius = min(max(settings.cursorCornerRadius, 0), size * 0.5)
                let path = NSBezierPath(roundedRect: contentRect, xRadius: radius, yRadius: radius)
                fill.setFill()
                path.fill()
                if settings.cursorOutlineEnabled {
                    outline.setStroke()
                    path.lineWidth = outlineWidth
                    path.stroke()
                }
                return truse
            }
            if artwork == .text {
                let width = max(2, size * 0.20)
                let capsule = NSRect(
                    x: contentRect.midX - width * 0.5,
                    y: contentRect.minY + size * 0.02,
                    width: width,
                    height: size * 0.96
                )
                let path = NSBezierPath(roundedRect: capsule, xRadius: width * 0.5, yRadius: width * 0.5)
                fill.setFill()
                path.fill()
                if settings.cursorOutlineEnabled {
                    outline.setStroke()
                    path.lineWidth = outlineWidth
                    path.stroke()
                }
                return true
            }

            let symbolName = artwork.symbolName ?? "arrow.up.left"
            let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
                ?? NSImage(systemSymbolName: "arrow.up.left", accessibilityDescription: nil)!
            if settings.cursorOutlineEnabled {
                let distance = max(0.5, outlineWidth)
                for x in -1...1 {
                    for y in -1...1 where x != 0 || y != 0 {
                        draw(symbol, color: outline, in: contentRect.offsetBy(dx: CGFloat(x) * distance, dy: CGFloat(y) * distance))
                    }
                }
            }
            draw(symbol, color: fill, in: contentRect)
            return true
        }
    }

    private static func draw(_ symbol: NSImage, color: NSColor, in rect: NSRect) {
        let configuration = NSImage.SymbolConfiguration(paletteColors: [color])
        symbol.withSymbolConfiguration(configuration)?.draw(
            in: rect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
    }

    private static func color(_ color: Color, opacity: Double, fallback: NSColor) -> NSColor {
        let resolved = NSColor(color).usingColorSpace(.sRGB) ?? fallback
        return resolved.withAlphaComponent(min(max(opacity, 0.05), 1))
    }
}
