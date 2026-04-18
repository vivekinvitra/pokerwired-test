import Foundation

enum CaptureMode: String, CaseIterable {
    case photo = "Photo"
    case video = "Video"
    case reel = "Reel"

    var icon: String {
        switch self {
        case .photo: return "camera.fill"
        case .video: return "video.fill"
        case .reel: return "film.fill"
        }
    }

    var maxDuration: Double? {
        switch self {
        case .photo: return nil
        case .video: return 60.0
        case .reel: return 30.0
        }
    }
}
