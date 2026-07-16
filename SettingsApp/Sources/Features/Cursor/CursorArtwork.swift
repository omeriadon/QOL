import AppKit

enum CursorArtwork: CaseIterable, Identifiable {
    case arrow
    case text
    case link
    case unavailable
    case busy
    case resizeHorizontal
    case resizeVertical
    case resizeDiagonalForward
    case resizeDiagonalBackward
    case move

    var id: Self { self }

    var title: String {
        switch self {
        case .arrow: "Arrow"
        case .text: "Text"
        case .link: "Link"
        case .unavailable: "Unavailable"
        case .busy: "Busy"
        case .resizeHorizontal: "Horizontal resize"
        case .resizeVertical: "Vertical resize"
        case .resizeDiagonalForward: "Diagonal resize"
        case .resizeDiagonalBackward: "Reverse diagonal"
        case .move: "Move"
        }
    }

    var symbolName: String? {
        switch self {
        case .arrow: "pointer.arrow.ipad"
        case .text: nil
        case .link: "arrow.up.left"
        case .unavailable: "pointer.arrow.slash"
        case .busy: "arrow.counterclockwise"
        case .resizeHorizontal: "chevron.left.chevron.right"
        case .resizeVertical: "chevron.up.chevron.down"
        case .resizeDiagonalForward: "arrow.up.left.and.arrow.down.right"
        case .resizeDiagonalBackward: "arrow.down.backward.and.arrow.up.forward"
        case .move: "arrow.up.and.down.and.arrow.left.and.right"
        }
    }
}
