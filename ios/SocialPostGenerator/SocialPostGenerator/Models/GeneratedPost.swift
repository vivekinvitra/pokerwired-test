import Foundation

struct GeneratedPost: Identifiable {
    let id = UUID()
    let platform: Platform
    let caption: String
    let hashtags: [String]
    let callToAction: String
    let title: String?          // YouTube only
    let description: String?    // YouTube only

    var fullPost: String {
        switch platform {
        case .youtube:
            var parts: [String] = []
            if let title { parts.append("TITLE:\n\(title)") }
            parts.append("DESCRIPTION:\n\(description ?? caption)")
            let tags = hashtags.map { "#\($0)" }.joined(separator: " ")
            if !tags.isEmpty { parts.append("TAGS:\n\(tags)") }
            if !callToAction.isEmpty { parts.append(callToAction) }
            return parts.joined(separator: "\n\n")
        default:
            var parts = [caption]
            if !callToAction.isEmpty { parts.append(callToAction) }
            let tags = hashtags.map { "#\($0)" }.joined(separator: " ")
            if !tags.isEmpty { parts.append(tags) }
            return parts.joined(separator: "\n\n")
        }
    }
}

struct MediaAnalysis {
    let subject: String
    let mood: String
    let setting: String
    let activities: [String]
    let aesthetics: [String]
    let suggestedNiche: String
}
