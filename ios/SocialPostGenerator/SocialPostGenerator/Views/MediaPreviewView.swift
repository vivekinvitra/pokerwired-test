import SwiftUI
import AVKit

struct MediaPreviewView: View {
    @EnvironmentObject var viewModel: PostGeneratorViewModel

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                mediaDisplay
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                actionBar
            }
        }
    }

    private var header: some View {
        HStack {
            Button(action: viewModel.reset) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
            Spacer()
            Text("Preview")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var mediaDisplay: some View {
        if let image = viewModel.capturedImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(16)
                .shadow(color: .black.opacity(0.4), radius: 20)
        } else if let url = viewModel.capturedVideoURL {
            VideoPlayer(player: AVPlayer(url: url))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(16)
        } else {
            Color.gray.opacity(0.2)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(16)
        }
    }

    private var actionBar: some View {
        VStack(spacing: 16) {
            Text("Ready to generate your post?")
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.7))

            HStack(spacing: 16) {
                Button(action: viewModel.reset) {
                    Label("Retake", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button(action: viewModel.proceedToPlatformSelect) {
                    Label("Continue", systemImage: "sparkles")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 40)
        .padding(.top, 16)
        .background(
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.8)],
                           startPoint: .top, endPoint: .bottom)
        )
    }
}
