# BikeFit

An iOS app that uses the back camera and on-device pose detection to analyze cycling body position and suggest bike fit adjustments.

## Overview

BikeFit walks a rider through a short, hands-free capture routine:

1. Point the phone's back camera at the rider from the side. Keep the camera at saddle height and centered between the two wheels. Make sure that your right side is facing the camera (this was done to make joints and detection simpler).
2. Tap **Start** and get out of frame; a 20-second countdown (with spoken cues) gives you time to start pedaling.
3. A 30-second recording automatically tracks the rider's right-side joints (wrist, elbow, shoulder, hip, knee, ankle) using Apple's Vision framework, capturing the frames of maximum and minimum knee extension.
4. A report screen shows both extension frames with the tracked skeleton overlaid, plus measured angles (knee, hip, torso, shoulder, elbow) against target ranges, color-coded by how far each is out of range.

### Sample Report

![Sample bike fit report](docs/sample-report.jpeg)

## Requirements

- Xcode 16 or later
- iOS 17 or later
- A physical iOS device with a back camera (the Simulator has no camera and no torch)

## Getting Started

1. Open `BikeFit.xcodeproj` in Xcode.
2. Select your development team under the target's Signing & Capabilities.
3. Build and run on a physical device.
4. Grant camera access when prompted.

## Tech Stack

- **SwiftUI** for the UI
- **AVFoundation** for camera capture, session management, and torch control
- **Vision** (`VNDetectHumanBodyPoseRequest`) for real-time body pose tracking
- **AVSpeechSynthesizer** for spoken countdown and status cues

## Project Structure

- `CameraManager.swift` — camera session setup, Vision processing, capture workflow state machine, audio/torch feedback
- `CameraPreviewView.swift` — live camera preview (`AVCaptureVideoPreviewLayer`)
- `StickFigureView.swift` — draws the tracked skeleton overlay
- `BikeFitMath.swift` — aspect-ratio-corrected angle math
- `BikeFitEvaluator.swift` — turns captured joint positions into fit results against target ranges
- `ReportData.swift` / `ReportView.swift` / `ReportContentView.swift` — the post-capture report screen
- `ContentView.swift` — top-level view wiring the workflow states together

## License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
