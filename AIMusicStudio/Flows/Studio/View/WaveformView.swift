// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct WaveformView: View {

    // MARK: - Properties
    let peaks: [CGFloat]
    let fraction: Double
    let seek: (Double) -> Void

    // MARK: - Layout
    var body: some View {
        GeometryReader { geometry in
            WaveformBars(peaks: peaks, highlight: 0..<max(0, fraction))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    seek(max(0, min(1, value.location.x / max(geometry.size.width, 1))))
                })
        }
        .frame(height: Margin.x16)
        .accessibilityRepresentation {
            Slider(value: Binding(get: { fraction }, set: seek), in: 0...1)
        }
    }

}

struct WaveformBars: View {

    // MARK: - Properties
    let peaks: [CGFloat]
    let highlight: Range<Double>

    // MARK: - Layout
    var body: some View {
        Canvas { context, size in
            let spacing = size.width / CGFloat(max(peaks.count, 1))
            var bars = Path()
            for (index, peak) in peaks.enumerated() {
                let height = max(Margin.x1, size.height * min(peak, 1))
                let start = CGFloat(index) * spacing
                let rect = CGRect(x: start, y: (size.height - height) / 2, width: spacing * 0.7, height: height)
                bars.addRoundedRect(in: rect, cornerSize: CGSize(width: Margin.x1, height: Margin.x1))
            }
            context.fill(bars, with: .color(Colors.textTertiary.color))
            let left = highlight.lowerBound * size.width
            let right = highlight.upperBound * size.width
            context.clip(to: Path(CGRect(x: left, y: 0, width: right - left, height: size.height)))
            context.fill(bars, with: .color(Colors.accentColor.color))
        }
    }

}
