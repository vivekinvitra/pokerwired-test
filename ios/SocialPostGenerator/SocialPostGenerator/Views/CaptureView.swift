import SwiftUI
import AVFoundation

struct CaptureView: View {
    @EnvironmentObject var viewModel: PostGeneratorViewModel
    @StateObject private var camera = CameraManager()
    @State private var hasPermission = false
    @State private var showPermissionAlert = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if hasPermission, let layer = camera.previewLayer {
                CameraPreviewView(previewLayer: layer)
                    .ignoresSafeArea()
            } else if !hasPermission {
                PermissionDeniedView()
            }

            VStack(spacing: 0) {
                topBar
                Spacer()
                bottomBar
            }

            if let image = camera.capturedImage {
                flashOverlay(image: image)
            }
        }
        .task { await checkPermissions() }
        .onChange(of: viewModel.captureMode) { mode in
            camera.setupSession(mode: mode)
        }
        .onChange(of: camera.capturedImage) { image in
            if let image {
                viewModel.useCapturedMedia(image: image, videoURL: nil)
                camera.reset()
            }
        }
        .onChange(of: camera.capturedVideoURL) { url in
            if let url {
                viewModel.useCapturedMedia(image: nil, videoURL: url)
                camera.reset()
            }
        }
        .alert("Camera Access Required", isPresented: $showPermissionAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please enable camera and microphone access in Settings.")
        }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        HStack {
            Button(action: { camera.flashMode = nextFlashMode }) {
                Image(systemName: flashIcon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
            Spacer()
            Text("InfluenceAI")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
            Spacer()
            Button(action: camera.toggleCamera) {
                Image(systemName: "camera.rotate.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    // MARK: - Bottom Bar
    private var bottomBar: some View {
        VStack(spacing: 24) {
            if camera.isRecording {
                RecordingTimerView(duration: camera.recordingDuration, max: viewModel.captureMode.maxDuration ?? 60)
            }

            modePicker

            HStack(spacing: 40) {
                galleryButton
                captureButton
                Color.clear.frame(width: 56, height: 56)
            }
        }
        .padding(.bottom, 40)
        .padding(.horizontal, 20)
        .background(
            LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.7)],
                           startPoint: .top, endPoint: .bottom)
        )
    }

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach(CaptureMode.allCases, id: \.self) { mode in
                Button(action: {
                    viewModel.captureMode = mode
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(mode.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(viewModel.captureMode == mode ? .yellow : .white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(Color.white.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var captureButton: some View {
        Button(action: handleCapture) {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 3)
                    .frame(width: 76, height: 76)

                if viewModel.captureMode == .photo {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 64, height: 64)
                } else {
                    Circle()
                        .fill(camera.isRecording ? Color.red : Color.red.opacity(0.8))
                        .frame(width: camera.isRecording ? 32 : 64, height: camera.isRecording ? 32 : 64)
                        .clipShape(camera.isRecording ? AnyShape(RoundedRectangle(cornerRadius: 6)) : AnyShape(Circle()))
                        .animation(.easeInOut(duration: 0.2), value: camera.isRecording)
                }
            }
        }
        .scaleEffect(camera.isRecording ? 0.9 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: camera.isRecording)
    }

    private var galleryButton: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.white.opacity(0.2))
            .frame(width: 56, height: 56)
            .overlay(
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 22))
                    .foregroundColor(.white)
            )
    }

    // MARK: - Flash Overlay
    private func flashOverlay(image: UIImage) -> some View {
        Color.white
            .ignoresSafeArea()
            .opacity(0.0)
            .onAppear {}
    }

    // MARK: - Helpers
    private func handleCapture() {
        switch viewModel.captureMode {
        case .photo:
            camera.capturePhoto()
        case .video, .reel:
            if camera.isRecording {
                camera.stopRecording()
            } else {
                camera.startRecording()
            }
        }
    }

    private func checkPermissions() async {
        let granted = await camera.requestPermissions()
        hasPermission = granted
        if granted {
            camera.setupSession(mode: viewModel.captureMode)
        } else {
            showPermissionAlert = true
        }
    }

    private var nextFlashMode: AVCaptureDevice.FlashMode {
        switch camera.flashMode {
        case .auto: return .on
        case .on: return .off
        case .off: return .auto
        @unknown default: return .auto
        }
    }

    private var flashIcon: String {
        switch camera.flashMode {
        case .auto: return "bolt.badge.automatic"
        case .on: return "bolt.fill"
        case .off: return "bolt.slash.fill"
        @unknown default: return "bolt.badge.automatic"
        }
    }
}

// MARK: - Supporting Views
struct RecordingTimerView: View {
    let duration: Double
    let max: Double

    private var progress: Double { min(duration / max, 1.0) }
    private var timeString: String {
        let seconds = Int(duration)
        let ms = Int((duration.truncatingRemainder(dividingBy: 1)) * 10)
        return String(format: "%02d:%01d", seconds, ms)
    }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.3))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.red)
                        .frame(width: geo.size.width * progress)
                        .animation(.linear(duration: 0.1), value: progress)
                }
            }
            .frame(height: 4)
            .padding(.horizontal, 40)

            HStack(spacing: 6) {
                Circle().fill(Color.red).frame(width: 8, height: 8)
                Text(timeString)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
            }
        }
    }
}

struct PermissionDeniedView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 60))
                .foregroundColor(.white.opacity(0.4))
            Text("Camera Access Required")
                .font(.headline)
                .foregroundColor(.white)
            Text("Enable camera access in Settings to capture content.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }
}
