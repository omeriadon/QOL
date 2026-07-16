import Foundation

enum CursorShapeStyle: String, CaseIterable, Identifiable {
    case roundedRectangle
    case sfArrow

    var id: Self { self }

    var title: String {
        switch self {
        case .roundedRectangle: "Rounded Rectangle"
        case .sfArrow: "SF Arrow"
        }
    }
}
