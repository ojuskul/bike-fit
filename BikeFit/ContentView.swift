//
//  ContentView.swift
//  BikeFit
//
//  Created by Ojas Kulkarni on 8/22/26.
//

import SwiftUI

struct ContentView: View {
    @State private var cameraManager = CameraManager()

    private var isStickFigureHidden: Bool {
        cameraManager.currentState == .countingDown || cameraManager.currentState == .recording
    }

    var body: some View {
        ZStack {
            CameraPreviewView(session: cameraManager.session)

            if !isStickFigureHidden {
                StickFigureView(bodyPoints: cameraManager.bodyPoints)
            }

            workflowOverlay
        }
        .ignoresSafeArea()
        .onAppear {
            cameraManager.start()
        }
        .onDisappear {
            cameraManager.stop()
        }
    }

    @ViewBuilder
    private var workflowOverlay: some View {
        switch cameraManager.currentState {
        case .idle:
            Button("Start") {
                cameraManager.startWorkflow()
            }
            .font(.title)
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .padding(.horizontal, 48)
            .padding(.vertical, 20)
            .background(Color.accentColor)
            .clipShape(Capsule())

        case .countingDown:
            Text("\(cameraManager.countdownTimer)")
                .font(.system(size: 140, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(radius: 10)

        case .recording:
            VStack {
                recordingIndicator
                    .padding(.top, 100)
                Spacer()
            }

        case .analyzing:
            if let reportData = cameraManager.reportData {
                ReportView(data: reportData) {
                    cameraManager.currentState = .idle
                }
            }

        case .finished:
            EmptyView()
        }
    }

    private var recordingIndicator: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.red)
                .frame(width: 10, height: 10)
            Text("Recording...")
                .font(.subheadline)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.black.opacity(0.5))
        .clipShape(Capsule())
    }

}

#Preview {
    ContentView()
}
