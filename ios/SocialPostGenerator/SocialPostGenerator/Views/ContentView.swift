import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = PostGeneratorViewModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Group {
                switch viewModel.screen {
                case .capture:
                    CaptureView()
                case .preview:
                    MediaPreviewView()
                case .platformSelect:
                    PlatformSelectView()
                case .generating:
                    GeneratingView()
                case .results:
                    ResultsView()
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
            .animation(.easeInOut(duration: 0.3), value: viewModel.screen)
        }
        .environmentObject(viewModel)
        .alert("Generation Failed", isPresented: $viewModel.showError) {
            Button("Try Again") { viewModel.screen = .platformSelect }
            Button("Cancel", role: .cancel) { viewModel.reset() }
        } message: {
            Text(viewModel.errorMessage ?? "Unknown error occurred.")
        }
    }
}
