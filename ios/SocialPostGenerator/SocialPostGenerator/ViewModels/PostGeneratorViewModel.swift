import SwiftUI
import AVFoundation
import Combine

enum AppScreen {
    case capture
    case preview
    case platformSelect
    case generating
    case results
}

@MainActor
final class PostGeneratorViewModel: ObservableObject {
    @Published var screen: AppScreen = .capture
    @Published var captureMode: CaptureMode = .photo
    @Published var capturedImage: UIImage?
    @Published var capturedVideoURL: URL?
    @Published var videoThumbnail: UIImage?
    @Published var selectedPlatforms: Set<Platform> = [.instagram, .x]
    @Published var generatedPosts: [GeneratedPost] = []
    @Published var isGenerating = false
    @Published var errorMessage: String?
    @Published var showError = false

    func useCapturedMedia(image: UIImage?, videoURL: URL?) {
        capturedImage = image
        capturedVideoURL = videoURL

        if let url = videoURL {
            videoThumbnail = generateThumbnail(from: url)
        }

        screen = .preview
    }

    func proceedToPlatformSelect() {
        screen = .platformSelect
    }

    func togglePlatform(_ platform: Platform) {
        if selectedPlatforms.contains(platform) {
            if selectedPlatforms.count > 1 { selectedPlatforms.remove(platform) }
        } else {
            selectedPlatforms.insert(platform)
        }
    }

    func generateContent() {
        guard !selectedPlatforms.isEmpty else { return }
        isGenerating = true
        screen = .generating

        Task {
            do {
                let platforms = Platform.allCases.filter { selectedPlatforms.contains($0) }

                let posts: [GeneratedPost]
                if let image = capturedImage {
                    posts = try await ClaudeContentService.shared.generatePosts(image: image, platforms: platforms)
                } else if capturedVideoURL != nil {
                    posts = try await ClaudeContentService.shared.generatePostsForVideo(
                        thumbnailImage: videoThumbnail,
                        captureMode: captureMode,
                        platforms: platforms
                    )
                } else {
                    posts = try await ClaudeContentService.shared.generatePosts(image: nil, platforms: platforms)
                }

                generatedPosts = posts
                screen = .results
            } catch {
                errorMessage = error.localizedDescription
                showError = true
                screen = .platformSelect
            }
            isGenerating = false
        }
    }

    func reset() {
        capturedImage = nil
        capturedVideoURL = nil
        videoThumbnail = nil
        generatedPosts = []
        selectedPlatforms = [.instagram, .x]
        errorMessage = nil
        screen = .capture
    }

    private func generateThumbnail(from url: URL) -> UIImage? {
        let asset = AVAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let time = CMTime(seconds: 0.1, preferredTimescale: 600)
        guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
