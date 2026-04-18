import AVFoundation
import SwiftUI
import Combine

enum CameraError: LocalizedError {
    case notAuthorized
    case setupFailed
    case captureFailed(String)

    var errorDescription: String? {
        switch self {
        case .notAuthorized: return "Camera access denied. Enable it in Settings."
        case .setupFailed: return "Failed to set up camera session."
        case .captureFailed(let msg): return "Capture failed: \(msg)"
        }
    }
}

@MainActor
final class CameraManager: NSObject, ObservableObject {
    @Published var previewLayer: AVCaptureVideoPreviewLayer?
    @Published var isRecording = false
    @Published var recordingDuration: Double = 0
    @Published var capturedImage: UIImage?
    @Published var capturedVideoURL: URL?
    @Published var error: CameraError?
    @Published var flashMode: AVCaptureDevice.FlashMode = .auto
    @Published var isFrontCamera = false

    private let session = AVCaptureSession()
    private var photoOutput = AVCapturePhotoOutput()
    private var videoOutput = AVCaptureMovieFileOutput()
    private var recordingTimer: Timer?
    private var maxDuration: Double = 60
    private var currentMode: CaptureMode = .photo

    override init() {
        super.init()
    }

    func requestPermissions() async -> Bool {
        let videoStatus = await AVCaptureDevice.requestAccess(for: .video)
        let audioStatus = await AVCaptureDevice.requestAccess(for: .audio)
        return videoStatus && audioStatus
    }

    func setupSession(mode: CaptureMode) {
        currentMode = mode
        maxDuration = mode.maxDuration ?? 60

        Task.detached { [weak self] in
            guard let self else { return }
            do {
                try await self.configureSession(mode: mode)
                await MainActor.run {
                    let layer = AVCaptureVideoPreviewLayer(session: self.session)
                    layer.videoGravity = .resizeAspectFill
                    self.previewLayer = layer
                }
                self.session.startRunning()
            } catch {
                await MainActor.run {
                    self.error = .setupFailed
                }
            }
        }
    }

    private func configureSession(mode: CaptureMode) throws {
        session.beginConfiguration()
        session.sessionPreset = mode == .photo ? .photo : .high

        // Remove existing inputs/outputs
        session.inputs.forEach { session.removeInput($0) }
        session.outputs.forEach { session.removeOutput($0) }

        let devicePosition: AVCaptureDevice.Position = isFrontCamera ? .front : .back
        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: devicePosition),
              let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
              session.canAddInput(videoInput) else {
            session.commitConfiguration()
            throw CameraError.setupFailed
        }
        session.addInput(videoInput)

        if mode != .photo {
            if let audioDevice = AVCaptureDevice.default(for: .audio),
               let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
               session.canAddInput(audioInput) {
                session.addInput(audioInput)
            }
            if session.canAddOutput(videoOutput) {
                session.addOutput(videoOutput)
            }
        }

        photoOutput = AVCapturePhotoOutput()
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.isHighResolutionCaptureEnabled = true
        }

        session.commitConfiguration()
    }

    func capturePhoto() {
        let settings = AVCapturePhotoSettings()
        settings.flashMode = flashMode
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func startRecording() {
        guard !videoOutput.isRecording else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        videoOutput.startRecording(to: url, recordingDelegate: self)
        isRecording = true
        recordingDuration = 0
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.recordingDuration += 0.1
                if self.recordingDuration >= self.maxDuration {
                    self.stopRecording()
                }
            }
        }
    }

    func stopRecording() {
        recordingTimer?.invalidate()
        recordingTimer = nil
        if videoOutput.isRecording {
            videoOutput.stopRecording()
        }
        isRecording = false
    }

    func toggleCamera() {
        isFrontCamera.toggle()
        setupSession(mode: currentMode)
    }

    func stopSession() {
        session.stopRunning()
    }

    func reset() {
        capturedImage = nil
        capturedVideoURL = nil
        recordingDuration = 0
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        Task { @MainActor in
            self.capturedImage = image
        }
    }
}

extension CameraManager: AVCaptureFileOutputRecordingDelegate {
    nonisolated func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        Task { @MainActor in
            if error == nil {
                self.capturedVideoURL = outputFileURL
            } else {
                self.error = .captureFailed(error?.localizedDescription ?? "Unknown")
            }
        }
    }
}
