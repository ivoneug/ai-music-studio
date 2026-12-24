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
            Canvas { context, size in
                let spacing = size.width / CGFloat(max(peaks.count, 1))
                for (index, peak) in peaks.enumerated() {
                    let height = max(Margin.x1, size.height * min(peak, 1))
                    let start = CGFloat(index) * spacing
                    let rect = CGRect(x: start, y: (size.height - height) / 2, width: spacing * 0.7, height: height)
                    let tint = start < fraction * size.width ? Colors.accentColor.color : Colors.textTertiary.color
                    context.fill(Path(roundedRect: rect, cornerRadius: Margin.x1), with: .color(tint))
                }
            }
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
