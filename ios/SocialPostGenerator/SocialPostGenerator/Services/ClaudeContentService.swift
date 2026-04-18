import Foundation
import UIKit

enum ContentServiceError: LocalizedError {
    case noAPIKey
    case networkError(String)
    case parseError
    case noMedia

    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "Anthropic API key not configured. Add ANTHROPIC_API_KEY to Config.plist."
        case .networkError(let msg): return "Network error: \(msg)"
        case .parseError: return "Failed to parse AI response."
        case .noMedia: return "No media provided for analysis."
        }
    }
}

// MARK: - Anthropic API Models
private struct AnthropicRequest: Encodable {
    let model: String
    let maxTokens: Int
    let messages: [Message]
    let system: String

    enum CodingKeys: String, CodingKey {
        case model, messages, system
        case maxTokens = "max_tokens"
    }

    struct Message: Encodable {
        let role: String
        let content: [ContentBlock]
    }

    struct ContentBlock: Encodable {
        let type: String
        let text: String?
        let source: ImageSource?

        enum CodingKeys: String, CodingKey { case type, text, source }
    }

    struct ImageSource: Encodable {
        let type: String
        let mediaType: String
        let data: String

        enum CodingKeys: String, CodingKey {
            case type
            case mediaType = "media_type"
            case data
        }
    }
}

private struct AnthropicResponse: Decodable {
    let content: [ResponseContent]

    struct ResponseContent: Decodable {
        let type: String
        let text: String?
    }

    var text: String? { content.first(where: { $0.type == "text" })?.text }
}

// MARK: - Service
final class ClaudeContentService {
    static let shared = ClaudeContentService()

    private let apiURL = "https://api.anthropic.com/v1/messages"
    private let model = "claude-opus-4-7"

    private var apiKey: String {
        // Read from Config.plist → ANTHROPIC_API_KEY, or env var for CI
        if let path = Bundle.main.path(forResource: "Config", ofType: "plist"),
           let dict = NSDictionary(contentsOfFile: path),
           let key = dict["ANTHROPIC_API_KEY"] as? String, !key.isEmpty {
            return key
        }
        return ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"] ?? ""
    }

    private let systemPrompt = """
    You are an elite social media content strategist and copywriter with 10 years of experience growing viral accounts across Instagram, YouTube, and X (Twitter). You have helped brands and influencers gain millions of followers. You understand platform algorithms, trending hooks, emotional triggers, and what makes content go viral.

    Your expertise includes:
    - Crafting magnetic captions that stop the scroll
    - Writing SEO-optimized YouTube titles and descriptions
    - Selecting trending, niche-specific hashtags that maximize reach
    - Tailoring tone per platform (casual/aesthetic for Instagram, educational/entertaining for YouTube, punchy/witty for X)
    - Creating irresistible calls-to-action that drive engagement
    - Identifying content pillars: lifestyle, inspiration, education, entertainment, transformation

    Always analyze the media deeply — the subject, mood, lighting, setting, emotion — then craft content that feels authentic, on-trend, and platform-native.
    """

    func generatePosts(image: UIImage?, platforms: [Platform]) async throws -> [GeneratedPost] {
        guard !apiKey.isEmpty else { throw ContentServiceError.noAPIKey }

        let imageBase64: String?
        let mediaType: String?

        if let image {
            let resized = resizeImageForAPI(image)
            imageBase64 = resized.jpegData(compressionQuality: 0.85)?.base64EncodedString()
            mediaType = "image/jpeg"
        } else {
            imageBase64 = nil
            mediaType = nil
        }

        var posts: [GeneratedPost] = []
        for platform in platforms {
            let post = try await generatePost(for: platform, imageBase64: imageBase64, mediaType: mediaType)
            posts.append(post)
        }
        return posts
    }

    func generatePostsForVideo(thumbnailImage: UIImage?, captureMode: CaptureMode, platforms: [Platform]) async throws -> [GeneratedPost] {
        guard !apiKey.isEmpty else { throw ContentServiceError.noAPIKey }

        let imageBase64: String?
        let mediaType: String?

        if let image = thumbnailImage {
            let resized = resizeImageForAPI(image)
            imageBase64 = resized.jpegData(compressionQuality: 0.85)?.base64EncodedString()
            mediaType = "image/jpeg"
        } else {
            imageBase64 = nil
            mediaType = nil
        }

        var posts: [GeneratedPost] = []
        for platform in platforms {
            let post = try await generatePost(for: platform, imageBase64: imageBase64, mediaType: mediaType, captureMode: captureMode)
            posts.append(post)
        }
        return posts
    }

    private func generatePost(for platform: Platform, imageBase64: String?, mediaType: String?, captureMode: CaptureMode = .photo) async throws -> GeneratedPost {
        let userPrompt = buildPrompt(platform: platform, captureMode: captureMode)

        var contentBlocks: [AnthropicRequest.ContentBlock] = []

        if let base64 = imageBase64, let mType = mediaType {
            contentBlocks.append(.init(
                type: "image",
                text: nil,
                source: .init(type: "base64", mediaType: mType, data: base64)
            ))
        }
        contentBlocks.append(.init(type: "text", text: userPrompt, source: nil))

        let request = AnthropicRequest(
            model: model,
            maxTokens: 1024,
            messages: [.init(role: "user", content: contentBlocks)],
            system: systemPrompt
        )

        let responseText = try await callAPI(request: request)
        return try parseResponse(responseText, platform: platform)
    }

    private func buildPrompt(platform: Platform, captureMode: CaptureMode) -> String {
        let mediaType: String
        switch captureMode {
        case .photo: mediaType = "photo"
        case .video: mediaType = "video"
        case .reel: mediaType = "short-form reel/video"
        }

        switch platform {
        case .instagram:
            return """
            Analyze this \(mediaType) and generate a viral Instagram post. Return ONLY valid JSON with these exact keys:
            {
              "caption": "engaging caption with line breaks using \\n, 125-150 words, storytelling hook in first line",
              "hashtags": ["tag1", "tag2", ...] (exactly 25-28 trending hashtags, mix of niche/broad/branded, no # prefix),
              "call_to_action": "one compelling CTA line (save, comment, share, follow)"
            }
            """
        case .youtube:
            return """
            Analyze this \(mediaType) and generate a viral YouTube post. Return ONLY valid JSON:
            {
              "title": "SEO-optimized clickbait-worthy title under 70 chars with power word/number",
              "description": "full video description 200-300 words with timestamps placeholder, keywords naturally embedded, links section",
              "hashtags": ["tag1", "tag2", ...] (10-12 SEO hashtags, no # prefix),
              "call_to_action": "subscribe + comment prompt"
            }
            """
        case .x:
            return """
            Analyze this \(mediaType) and generate a viral X (Twitter) post. Return ONLY valid JSON:
            {
              "caption": "punchy tweet under 240 chars, starts with a hook, uses line breaks for readability",
              "hashtags": ["tag1", "tag2", "tag3"] (max 3-4 trending hashtags, no # prefix),
              "call_to_action": "short retweet/reply prompt (optional, include in caption if fits)"
            }
            """
        }
    }

    private func callAPI(request: AnthropicRequest) async throws -> String {
        var urlRequest = URLRequest(url: URL(string: apiURL)!)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)

        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ContentServiceError.networkError("Status \((response as? HTTPURLResponse)?.statusCode ?? 0): \(body)")
        }

        let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        guard let text = decoded.text else { throw ContentServiceError.parseError }
        return text
    }

    private func parseResponse(_ text: String, platform: Platform) throws -> GeneratedPost {
        // Extract JSON from potential markdown code blocks
        let jsonString = extractJSON(from: text)
        guard let data = jsonString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ContentServiceError.parseError
        }

        let caption = json["caption"] as? String ?? ""
        let hashtags = json["hashtags"] as? [String] ?? []
        let cta = json["call_to_action"] as? String ?? ""
        let title = json["title"] as? String
        let description = json["description"] as? String

        let limitedHashtags = Array(hashtags.prefix(platform.hashtagLimit))

        return GeneratedPost(
            platform: platform,
            caption: caption,
            hashtags: limitedHashtags,
            callToAction: cta,
            title: title,
            description: description
        )
    }

    private func extractJSON(from text: String) -> String {
        // Strip markdown code fences if present
        if let start = text.range(of: "{"), let end = text.range(of: "}", options: .backwards) {
            return String(text[start.lowerBound...end.upperBound])
        }
        return text
    }

    private func resizeImageForAPI(_ image: UIImage, maxDimension: CGFloat = 1568) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}
