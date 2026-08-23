//
//  ReportData.swift
//  BikeFit
//

import UIKit
import Vision

struct ReportData {
    let maxExtensionImage: UIImage?
    let maxExtensionBodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    let maxExtensionKneeAngle: Double

    let minExtensionImage: UIImage?
    let minExtensionBodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    let minExtensionKneeAngle: Double

    /// Frame width / frame height at capture time. Needed to correct for Vision's
    /// normalized points not being on a 1:1 square when re-deriving angles from
    /// `maxExtensionBodyPoints` / `minExtensionBodyPoints`.
    let aspectRatio: CGFloat
}
