//
//  ReportView.swift
//  BikeFit
//

import SwiftUI

struct ReportView: View {
    let data: ReportData
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ReportContentView(data: data)

            Button("Done / Retest", action: onDone)
                .buttonStyle(.borderedProminent)
                .padding()
        }
        .background(Color.white)
    }
}
