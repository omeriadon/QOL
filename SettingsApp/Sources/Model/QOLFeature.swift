import Foundation

enum QOLFeature: String, CaseIterable, Identifiable {
    case musicPulse
    case cursor
    case folderLook

    var id: Self { self }

    var title: String {
        switch self {
        case .musicPulse: "Music Pulse"
        case .cursor: "Cursor"
        case .folderLook: "Folder Look"
        }
    }

    var systemImage: String {
        switch self {
        case .musicPulse: "music.note"
        case .cursor: "cursorarrow"
        case .folderLook: "folder"
        }
    }
}
