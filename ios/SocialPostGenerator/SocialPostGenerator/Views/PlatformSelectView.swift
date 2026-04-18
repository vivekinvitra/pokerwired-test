import SwiftUI

struct PlatformSelectView: View {
    @EnvironmentObject var viewModel: PostGeneratorViewModel

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.bottom, 8)

                ScrollView {
                    VStack(spacing: 24) {
                        mediaThumbnail
                        platformGrid
                        generateButton
                    }
                    .padding(20)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Button(action: { viewModel.screen = .preview }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
            Spacer()
            Text("Choose Platforms")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var mediaThumbnail: some View {
        Group {
            if let image = viewModel.capturedImage ?? viewModel.videoThumbnail {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            }
        }
    }

    private var platformGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select platforms to generate posts for")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.5))

            ForEach(Platform.allCases) { platform in
                PlatformToggleRow(
                    platform: platform,
                    isSelected: viewModel.selectedPlatforms.contains(platform),
                    action: { viewModel.togglePlatform(platform) }
                )
            }
        }
    }

    private var generateButton: some View {
        Button(action: viewModel.generateContent) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .bold))
                Text("Generate Posts")
                    .font(.system(size: 17, weight: .bold))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                LinearGradient(
                    colors: [Color(hex: "FFD700"), Color(hex: "FF8C00")],
                    startPoint: .leading, endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .disabled(viewModel.selectedPlatforms.isEmpty)
        .opacity(viewModel.selectedPlatforms.isEmpty ? 0.5 : 1)
    }
}

struct PlatformToggleRow: View {
    let platform: Platform
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(platform.color.opacity(0.15))
                        .frame(width: 48, height: 48)
                    Image(systemName: platform.icon)
                        .font(.system(size: 22))
                        .foregroundColor(platform.color)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(platform.rawValue)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text(platformSubtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? Color(hex: "FFD700") : .white.opacity(0.3))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Color.white.opacity(0.08) : Color.white.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(isSelected ? Color(hex: "FFD700").opacity(0.4) : Color.clear, lineWidth: 1)
                    )
            )
        }
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }

    private var platformSubtitle: String {
        switch platform {
        case .instagram: return "Caption · 30 hashtags · CTA"
        case .youtube: return "Title · Description · SEO tags"
        case .x: return "Tweet · 280 chars · trending tags"
        }
    }
}
