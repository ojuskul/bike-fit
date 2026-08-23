//
//  CameraManager.swift
//  BikeFit
//

import AVFAudio
import AVFoundation
import CoreImage
import Observation
import UIKit
import Vision

enum AppState: Equatable {
    case idle
    case countingDown
    case recording
    case analyzing
    case finished
}

@Observable
final class CameraManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()

    var isAuthorized = false
    var errorMessage: String?
    var bodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    var currentState: AppState = .idle
    var countdownTimer: Int = 20
    var reportData: ReportData?

    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.bikefit.cameraSessionQueue")
    private let videoOutputQueue = DispatchQueue(label: "com.bikefit.videoOutputQueue")
    private let ciContext = CIContext()
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var countdownDispatchTimer: Timer?
    private var recordingDispatchTimer: Timer?
    private var captureDevice: AVCaptureDevice?

    // Extrema-tracking working state. These are touched ONLY from `videoOutputQueue`
    // (never from main), so they're excluded from Observation tracking rather than
    // updated through the usual main-thread hop `applyDetection` uses for UI state.
    @ObservationIgnored private var isCapturingExtrema = false
    @ObservationIgnored private var currentMaxKneeAngle: Double = 0
    @ObservationIgnored private var currentMinKneeAngle: Double = 180
    @ObservationIgnored private var maxExtensionImage: UIImage?
    @ObservationIgnored private var maxExtensionBodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    @ObservationIgnored private var minExtensionImage: UIImage?
    @ObservationIgnored private var minExtensionBodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    @ObservationIgnored private var lastAspectRatio: CGFloat = 1

    func start() {
        Task {
            await requestAuthorizationIfNeeded()
            guard isAuthorized else { return }
            configureSession()
            sessionQueue.async { [weak self] in
                self?.session.startRunning()
            }
        }
    }

    func stop() {
        countdownDispatchTimer?.invalidate()
        recordingDispatchTimer?.invalidate()
        videoOutputQueue.async { [weak self] in
            self?.isCapturingExtrema = false
        }
        sessionQueue.async { [weak self] in
            self?.session.stopRunning()
        }
    }

    func startWorkflow() {
        countdownTimer = 20
        reportData = nil
        currentState = .countingDown

        countdownDispatchTimer?.invalidate()
        countdownDispatchTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }

            self.countdownTimer -= 1

            switch self.countdownTimer {
            case 10: self.speak("Ten seconds")
            case 3: self.speak("Three")
            case 2: self.speak("Two")
            case 1: self.speak("One")
            default: break
            }

            if self.countdownTimer <= 0 {
                timer.invalidate()
                self.beginRecording()
            }
        }
    }

    private func beginRecording() {
        currentState = .recording
        speak("Recording started. Pedal normally.")
        flashTorch()

        videoOutputQueue.async { [weak self] in
            guard let self else { return }
            self.currentMaxKneeAngle = 0
            self.currentMinKneeAngle = 180
            self.maxExtensionImage = nil
            self.maxExtensionBodyPoints = [:]
            self.minExtensionImage = nil
            self.minExtensionBodyPoints = [:]
            self.isCapturingExtrema = true
        }

        recordingDispatchTimer?.invalidate()
        recordingDispatchTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: false) { [weak self] _ in
            self?.finishRecording()
        }
    }

    private func finishRecording() {
        // Dispatched onto the same serial queue that owns the extrema state, so this
        // runs after every already-queued frame callback and sees the final values.
        videoOutputQueue.async { [weak self] in
            guard let self else { return }
            self.isCapturingExtrema = false

            let report = ReportData(
                maxExtensionImage: self.maxExtensionImage,
                maxExtensionBodyPoints: self.maxExtensionBodyPoints,
                maxExtensionKneeAngle: self.currentMaxKneeAngle,
                minExtensionImage: self.minExtensionImage,
                minExtensionBodyPoints: self.minExtensionBodyPoints,
                minExtensionKneeAngle: self.currentMinKneeAngle,
                aspectRatio: self.lastAspectRatio
            )

            DispatchQueue.main.async {
                self.reportData = report
                self.currentState = .analyzing
                self.speak("Capture complete. You can stop pedaling.")
                self.flashTorch()
            }
        }
    }

    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        speechSynthesizer.speak(utterance)
    }

    private func flashTorch() {
        guard let device = captureDevice, device.hasTorch, device.isTorchModeSupported(.on) else { return }

        do {
            try device.lockForConfiguration()
            device.torchMode = .on
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                device.torchMode = .off
                device.unlockForConfiguration()
            }
        } catch {
            print("Failed to activate torch: \(error.localizedDescription)")
        }
    }

    private func requestAuthorizationIfNeeded() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isAuthorized = true
        case .notDetermined:
            isAuthorized = await AVCaptureDevice.requestAccess(for: .video)
        case .denied, .restricted:
            isAuthorized = false
            errorMessage = "Camera access is denied. Enable it in Settings to use this feature."
        @unknown default:
            isAuthorized = false
        }
    }

    private func configureSession() {
        sessionQueue.sync {
            session.beginConfiguration()
            defer { session.commitConfiguration() }

            session.sessionPreset = .high

            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
                errorMessage = "Unable to access the back camera."
                return
            }
            captureDevice = device

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if session.canAddInput(input) {
                    session.addInput(input)
                } else {
                    errorMessage = "Unable to add camera input to the session."
                    return
                }
            } catch {
                errorMessage = "Failed to create camera input: \(error.localizedDescription)"
                return
            }

            videoOutput.setSampleBufferDelegate(self, queue: videoOutputQueue)
            videoOutput.alwaysDiscardsLateVideoFrames = true
            if session.canAddOutput(videoOutput) {
                session.addOutput(videoOutput)
            } else {
                errorMessage = "Unable to add video output to the session."
            }
        }
    }

    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // The back camera delivers native-landscape buffers. Vision reports normalized
        // points relative to the image AFTER rotating it upright per `orientation`, so
        // `.right` (landscape -> portrait) swaps which raw dimension is width vs. height.
        let uprightWidth = CGFloat(CVPixelBufferGetHeight(pixelBuffer))
        let uprightHeight = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let aspectRatio = uprightWidth / uprightHeight
        lastAspectRatio = aspectRatio

        let requestHandler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right)
        let request = VNDetectHumanBodyPoseRequest()

        do {
            try requestHandler.perform([request])
            guard let observation = request.results?.first,
                  observation.confidence > 0.5,
                  let (points, angles) = extractBodyPose(observation, aspectRatio: aspectRatio) else {
                applyDetection(points: [:])
                return
            }

            print("""
            Knee: \(format(angles.kneeAngle)) | Hip: \(format(angles.hipAngle)) | \
            Shoulder: \(format(angles.shoulderAngle)) | Elbow: \(format(angles.elbowAngle)) | \
            Torso: \(format(angles.torsoAngle))
            """)

            // `isCapturingExtrema` is only ever read/written here on `videoOutputQueue`,
            // so this is a same-queue, race-free check even though the state was
            // toggled from a main-thread Timer callback via an explicit dispatch.
            if isCapturingExtrema, let kneeAngle = angles.kneeAngle {
                captureExtremaIfNeeded(kneeAngle: kneeAngle, points: points, pixelBuffer: pixelBuffer)
            }

            applyDetection(points: points)
        } catch {
            print("Failed to perform body pose request: \(error.localizedDescription)")
        }
    }

    private func extractBodyPose(
        _ observation: VNHumanBodyPoseObservation,
        aspectRatio: CGFloat
    ) -> ([VNHumanBodyPoseObservation.JointName: CGPoint], BikeFitAngles)? {
        let jointNames: [VNHumanBodyPoseObservation.JointName] = [
            .rightWrist, .rightElbow, .rightShoulder, .rightHip, .rightKnee, .rightAnkle
        ]

        do {
            var points: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
            for jointName in jointNames {
                let point = try observation.recognizedPoint(jointName)
                if point.confidence > 0.5 {
                    points[jointName] = point.location
                }
            }
            let angles = BikeFitMath.computeFitAngles(from: points, aspectRatio: aspectRatio)
            return (points, angles)
        } catch {
            print("Failed to extract recognized points: \(error.localizedDescription)")
            return nil
        }
    }

    /// Renders a new best-frame image only when a frame actually beats the running
    /// extremum, instead of retaining the raw `CMSampleBuffer` for the whole 30s
    /// recording. Holding onto a live sample buffer that long would pin one of
    /// `AVCaptureVideoDataOutput`'s finite pixel-buffer-pool slots and risks starving
    /// the pool, which stalls or drops incoming camera frames.
    private func captureExtremaIfNeeded(
        kneeAngle: Double,
        points: [VNHumanBodyPoseObservation.JointName: CGPoint],
        pixelBuffer: CVPixelBuffer
    ) {
        let isNewMax = kneeAngle > currentMaxKneeAngle
        let isNewMin = kneeAngle < currentMinKneeAngle
        guard isNewMax || isNewMin else { return }
        guard let image = renderImage(from: pixelBuffer) else { return }

        if isNewMax {
            currentMaxKneeAngle = kneeAngle
            maxExtensionImage = image
            maxExtensionBodyPoints = points
        }

        if isNewMin {
            currentMinKneeAngle = kneeAngle
            minExtensionImage = image
            minExtensionBodyPoints = points
        }
    }

    private func renderImage(from pixelBuffer: CVPixelBuffer) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: 1.0, orientation: .right)
    }

    private func format(_ angle: Double?) -> String {
        guard let angle else { return "--" }
        return String(format: "%.1f", angle)
    }

    private func applyDetection(points: [VNHumanBodyPoseObservation.JointName: CGPoint]) {
        DispatchQueue.main.async { [weak self] in
            self?.bodyPoints = points
        }
    }
}
