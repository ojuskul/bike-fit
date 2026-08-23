//
//  BikeFitEvaluator.swift
//  BikeFit
//

import CoreGraphics
import Foundation
import Vision

enum FitStatus {
    case good
    case minor
    case major
}

struct FitResult: Identifiable {
    let id = UUID()
    let parameter: String
    let measuredAngle: Double
    let targetRange: String
    let correction: String
    let status: FitStatus
}

struct BikeFitEvaluator {
    private static let minorToleranceDegrees = 5.0

    // Max Ext Ankle is intentionally omitted: it would need a true ankle interior
    // angle, which requires a toe/foot joint Vision's 2D body pose doesn't provide.
    static func evaluate(data: ReportData) -> [FitResult] {
        [
            evaluateMaxExtensionKnee(data: data),
            evaluateMinExtensionKnee(data: data),
            evaluateMinExtensionTorso(data: data),
            evaluateMinExtensionShoulder(data: data),
            evaluateMinExtensionElbow(data: data)
        ].compactMap { $0 }
    }

    private static func evaluateMaxExtensionKnee(data: ReportData) -> FitResult? {
        guard let hip = data.maxExtensionBodyPoints[.rightHip],
              let knee = data.maxExtensionBodyPoints[.rightKnee],
              let ankle = data.maxExtensionBodyPoints[.rightAnkle] else { return nil }

        let angle = BikeFitMath.interiorAngle(a: hip, b: knee, c: ankle, aspectRatio: data.aspectRatio)
        let range = 145.0...155.0
        let status = status(for: angle, in: range)

        let correction: String
        switch status {
        case .good:
            correction = ""
        case .minor, .major:
            correction = angle > range.upperBound
                ? "Saddle is too high. Lower saddle in 3-5mm increments. Watch for hip rocking."
                : "Saddle is too low. Raise saddle in 3-5mm increments to prevent knee pain."
        }

        return FitResult(
            parameter: "Max Ext Knee",
            measuredAngle: angle,
            targetRange: "145\u{00B0} - 155\u{00B0}",
            correction: correction,
            status: status
        )
    }

    private static func evaluateMinExtensionKnee(data: ReportData) -> FitResult? {
        guard let hip = data.minExtensionBodyPoints[.rightHip],
              let knee = data.minExtensionBodyPoints[.rightKnee],
              let ankle = data.minExtensionBodyPoints[.rightAnkle] else { return nil }

        let angle = BikeFitMath.interiorAngle(a: hip, b: knee, c: ankle, aspectRatio: data.aspectRatio)
        let range = 65.0...80.0
        let status = status(for: angle, in: range)

        let correction: String
        switch status {
        case .good:
            correction = ""
        case .minor, .major:
            correction = angle > range.upperBound
                ? "Saddle may be slightly high. Check fore/aft position."
                : "Knee heavily compressed. Raise saddle if max extension allows, or consider shorter cranks."
        }

        return FitResult(
            parameter: "Min Ext Knee",
            measuredAngle: angle,
            targetRange: "65\u{00B0} - 80\u{00B0}",
            correction: correction,
            status: status
        )
    }

    private static func evaluateMinExtensionTorso(data: ReportData) -> FitResult? {
        guard let hip = data.minExtensionBodyPoints[.rightHip],
              let shoulder = data.minExtensionBodyPoints[.rightShoulder] else { return nil }

        let angle = BikeFitMath.horizontalAngle(p1: hip, p2: shoulder, aspectRatio: data.aspectRatio)
        let range = 40.0...50.0
        let status = status(for: angle, in: range)

        let correction: String
        switch status {
        case .good:
            correction = ""
        case .minor, .major:
            correction = angle > range.upperBound
                ? "Very upright. Lower handlebars by removing spacers or use a longer stem."
                : "Very aggressive. Raise handlebars by adding spacers or use a shorter stem."
        }

        return FitResult(
            parameter: "Min Ext Torso",
            measuredAngle: angle,
            targetRange: "40\u{00B0} - 50\u{00B0}",
            correction: correction,
            status: status
        )
    }

    private static func evaluateMinExtensionShoulder(data: ReportData) -> FitResult? {
        guard let hip = data.minExtensionBodyPoints[.rightHip],
              let shoulder = data.minExtensionBodyPoints[.rightShoulder],
              let elbow = data.minExtensionBodyPoints[.rightElbow] else { return nil }

        let angle = BikeFitMath.interiorAngle(a: hip, b: shoulder, c: elbow, aspectRatio: data.aspectRatio)
        let range = 80.0...100.0
        let status = status(for: angle, in: range)

        let correction: String
        switch status {
        case .good:
            correction = ""
        case .minor, .major:
            correction = angle > range.upperBound
                ? "Overreached. Install a shorter stem or move brake hoods closer."
                : "Cramped. Install a longer stem or check if saddle is too far forward."
        }

        return FitResult(
            parameter: "Min Ext Shoulder",
            measuredAngle: angle,
            targetRange: "80\u{00B0} - 100\u{00B0}",
            correction: correction,
            status: status
        )
    }

    private static func evaluateMinExtensionElbow(data: ReportData) -> FitResult? {
        guard let shoulder = data.minExtensionBodyPoints[.rightShoulder],
              let elbow = data.minExtensionBodyPoints[.rightElbow],
              let wrist = data.minExtensionBodyPoints[.rightWrist] else { return nil }

        let angle = BikeFitMath.interiorAngle(a: shoulder, b: elbow, c: wrist, aspectRatio: data.aspectRatio)
        let range = 145.0...165.0
        let status = status(for: angle, in: range)

        let correction: String
        switch status {
        case .good:
            correction = ""
        case .minor, .major:
            correction = angle > range.upperBound
                ? "Arms locked out. Shorten overall reach or raise handlebars."
                : "Excessive bend. Increase reach with a longer stem or lower handlebars."
        }

        return FitResult(
            parameter: "Min Ext Elbow",
            measuredAngle: angle,
            targetRange: "145\u{00B0} - 165\u{00B0}",
            correction: correction,
            status: status
        )
    }

    private static func status(for angle: Double, in range: ClosedRange<Double>) -> FitStatus {
        if range.contains(angle) {
            return .good
        }
        let deviation = angle > range.upperBound ? angle - range.upperBound : range.lowerBound - angle
        return deviation <= minorToleranceDegrees ? .minor : .major
    }
}
