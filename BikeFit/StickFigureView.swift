//
//  StickFigureView.swift
//  BikeFit
//

import SwiftUI
import Vision

struct StickFigureView: View {
    let bodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint]

    private static let connectionOrder: [VNHumanBodyPoseObservation.JointName] = [
        .rightWrist, .rightElbow, .rightShoulder, .rightHip, .rightKnee, .rightAnkle
    ]

    var body: some View {
        GeometryReader { geometry in
            let screenPoints = Self.connectionOrder.compactMap { jointName in
                bodyPoints[jointName].map { convert($0, in: geometry.size) }
            }

            Path { path in
                guard let first = screenPoints.first else { return }
                path.move(to: first)
                for point in screenPoints.dropFirst() {
                    path.addLine(to: point)
                }
            }
            .stroke(Color.green, lineWidth: 6)

            ForEach(Self.connectionOrder, id: \.self) { jointName in
                if let point = bodyPoints[jointName] {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 14, height: 14)
                        .position(convert(point, in: geometry.size))
                }
            }
        }
    }

    /// Vision reports normalized points with a bottom-left origin; SwiftUI's
    /// coordinate space has a top-left origin, so the Y axis must be flipped.
    private func convert(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: point.x * size.width, y: (1.0 - point.y) * size.height)
    }
}
