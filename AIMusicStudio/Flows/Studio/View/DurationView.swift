// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct DurationView: View {

    // MARK: - Properties
    @Binding var seconds: Int

    // MARK: - Computed properties
    private var selected: Int {
        seconds == 0 ? Draft.durations.upperBound : seconds
    }

    private var position: Binding<Double> {
        Binding(get: { Double(selected) }, set: { seconds = Int($0.rounded()) })
    }

    private var displayTime: String {
        seconds == 0 ? Localizations.Studio.auto : time(seconds)
    }

    // MARK: - Layout
    var body: some View {
        HStack(spacing: Margin.x5) {
            Slider(value: position, in: Double(Draft.durations.lowerBound)...Double(Draft.durations.upperBound)) {
                Text(Localizations.Studio.duration)
            }
            .labelsHidden()
            .accessibilityValue(displayTime)
            .frame(minWidth: Margin.x(52), maxWidth: Margin.x(130))
            Menu {
                ForEach(Draft.presets, id: \.self) { preset in
                    Button(time(preset)) {
                        seconds = preset
                    }
                }
                Divider()
                Button(Localizations.Studio.auto) {
                    seconds = 0
                }
            } label: {
                Text(displayTime)
                    .monospacedDigit()
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Stepper(Localizations.Studio.duration, value: Binding(get: { selected }, set: { seconds = $0 }), in: Draft.durations)
                .labelsHidden()
        }
    }

    private func time(_ value: Int) -> String {
        String(format: "%d:%02d", value / 60, value % 60)
    }

}
