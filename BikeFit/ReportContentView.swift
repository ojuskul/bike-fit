//
//  ReportContentView.swift
//  BikeFit
//

import SwiftUI
import Vision

struct ReportContentView: View {
    let data: ReportData

    private var results: [FitResult] {
        BikeFitEvaluator.evaluate(data: data)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 1) {
                extensionFrame(image: data.maxExtensionImage, bodyPoints: data.maxExtensionBodyPoints)
                extensionFrame(image: data.minExtensionImage, bodyPoints: data.minExtensionBodyPoints)
            }

            ScrollView {
                VStack(spacing: 16) {
                    ForEach(results) { result in
                        resultCard(result)
                    }
                }
                .padding()
            }
        }
        .background(Color.white)
    }

    @ViewBuilder
    private func extensionFrame(
        image: UIImage?,
        bodyPoints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    ) -> some View {
        if let image {
            ZStack {
                Image(uiImage: image)
                    .resizable()
                StickFigureView(bodyPoints: bodyPoints)
            }
            .aspectRatio(image.size, contentMode: .fit)
        } else {
            ZStack {
                Color.gray.opacity(0.15)
                Text("No frame captured")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
        }
    }

    private func resultCard(_ result: FitResult) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(result.parameter)
                    .font(.headline)
                    .foregroundStyle(.black)
                Spacer()
                Text("\(result.measuredAngle, specifier: "%.1f")\u{00B0}")
                    .font(.headline)
                    .foregroundStyle(.black)
            }

            Text(result.targetRange)
                .font(.caption)
                .foregroundStyle(.gray)

            if result.status != .good {
                Text(result.correction)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(textColor(for: result.status))
            }
        }
        .padding()
        .background(cardColor(for: result.status))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func cardColor(for status: FitStatus) -> Color {
        switch status {
        case .good: Color.green.opacity(0.15)
        case .minor: Color.yellow.opacity(0.2)
        case .major: Color.red.opacity(0.15)
        }
    }

    private func textColor(for status: FitStatus) -> Color {
        switch status {
        case .good: .green
        case .minor: Color(red: 0.65, green: 0.42, blue: 0.0)
        case .major: .red
        }
    }
}
