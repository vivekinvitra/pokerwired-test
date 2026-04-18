import SwiftUI

enum Platform: String, CaseIterable, Identifiable {
    case instagram = "Instagram"
    case youtube = "YouTube"
    case x = "X (Twitter)"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .instagram: return "camera.filters"
        case .youtube: return "play.rectangle.fill"
        case .x: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .instagram: return Color(red: 0.83, green: 0.16, blue: 0.49)
        case .youtube: return .red
        case .x: return .white
        }
    }

    var characterLimit: Int? {
        switch self {
        case .instagram: return nil
        case .youtube: return nil
        case .x: return 280
        }
    }

    var hashtagLimit: Int {
        switch self {
        case .instagram: return 30
        case .youtube: return 15
        case .x: return 5
        }
    }
}
