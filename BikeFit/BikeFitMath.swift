//
//  BikeFitMath.swift
//  BikeFit
//

import CoreGraphics
import Foundation
import Vision

struct BikeFitAngles {
    var kneeAngle: Double?
    var hipAngle: Double?
    var shoulderAngle: Double?
    var elbowAngle: Double?
    var torsoAngle: Double?
}

struct BikeFitMath {
    /// Interior angle at vertex `b`, in degrees, formed by rays `b->a` and `b->c`.
    /// `aspectRatio` (frame width / frame height) corrects for Vision's normalized
    /// points not being on a 1:1 square, so the angle reflects real proportions.
    static func interiorAngle(a: CGPoint, b: CGPoint, c: CGPoint, aspectRatio: CGFloat) -> Double {
        let scaledA = scale(a, by: aspectRatio)
        let scaledB = scale(b, by: aspectRatio)
        let scaledC = scale(c, by: aspectRatio)

        let ba = CGVector(dx: scaledA.x - scaledB.x, dy: scaledA.y - scaledB.y)
        let bc = CGVector(dx: scaledC.x - scaledB.x, dy: scaledC.y - scaledB.y)

        let baMagnitude = sqrt(ba.dx * ba.dx + ba.dy * ba.dy)
        let bcMagnitude = sqrt(bc.dx * bc.dx + bc.dy * bc.dy)
        guard baMagnitude > 0, bcMagnitude > 0 else { return 0 }

        let dotProduct = ba.dx * bc.dx + ba.dy * bc.dy
        let cosineAngle = max(-1, min(1, dotProduct / (baMagnitude * bcMagnitude)))

        return acos(cosineAngle) * 180 / .pi
    }

    /// Angle of the segment `p1->p2`, in degrees, relative to a 0-degree horizontal axis.
    /// 0 means perfectly horizontal, 90 means perfectly vertical.
    static func horizontalAngle(p1: CGPoint, p2: CGPoint, aspectRatio: CGFloat) -> Double {
        let scaledP1 = scale(p1, by: aspectRatio)
        let scaledP2 = scale(p2, by: aspectRatio)

        let dx = scaledP2.x - scaledP1.x
        let dy = scaledP2.y - scaledP1.y
        guard dx != 0 || dy != 0 else { return 0 }

        var degrees = abs(atan2(dy, dx) * 180 / .pi)
        if degrees > 90 { degrees = 180 - degrees }
        return degrees
    }

    /// Computes the clinical bike-fit angles reachable from the tracked right-side joints.
    /// Any angle whose required joints are missing from `points` is left `nil`.
    static func computeFitAngles(
        from points: [VNHumanBodyPoseObservation.JointName: CGPoint],
        aspectRatio: CGFloat
    ) -> BikeFitAngles {
        var angles = BikeFitAngles()

        if let hip = points[.rightHip], let knee = points[.rightKnee], let ankle = points[.rightAnkle] {
            angles.kneeAngle = interiorAngle(a: hip, b: knee, c: ankle, aspectRatio: aspectRatio)
        }

        if let shoulder = points[.rightShoulder], let hip = points[.rightHip], let knee = points[.rightKnee] {
            angles.hipAngle = interiorAngle(a: shoulder, b: hip, c: knee, aspectRatio: aspectRatio)
        }

        if let hip = points[.rightHip], let shoulder = points[.rightShoulder], let elbow = points[.rightElbow] {
            angles.shoulderAngle = interiorAngle(a: hip, b: shoulder, c: elbow, aspectRatio: aspectRatio)
        }

        if let shoulder = points[.rightShoulder], let elbow = points[.rightElbow], let wrist = points[.rightWrist] {
            angles.elbowAngle = interiorAngle(a: shoulder, b: elbow, c: wrist, aspectRatio: aspectRatio)
        }

        if let hip = points[.rightHip], let shoulder = points[.rightShoulder] {
            angles.torsoAngle = horizontalAngle(p1: hip, p2: shoulder, aspectRatio: aspectRatio)
        }

        return angles
    }

    private static func scale(_ point: CGPoint, by aspectRatio: CGFloat) -> CGPoint {
        CGPoint(x: point.x * aspectRatio, y: point.y)
    }
}
