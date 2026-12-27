// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct DurationView: View {

    // MARK: - Properties
    @Binding var seconds: Int
    var minimum = Draft.durations.lowerBound
    var allowsAuto = true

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
            Slider(value: position, in: Double(min(minimum, Draft.durations.upperBound - 1))...Double(Draft.durations.upperBound)) {
                Text(Localizations.Studio.duration)
            }
            .disabled(minimum == Draft.durations.upperBound)
            .labelsHidden()
            .accessibilityValue(displayTime)
            .frame(minWidth: Margin.x(52), maxWidth: Margin.x(130))
            Menu {
                ForEach(Draft.presets.filter { $0 >= minimum }, id: \.self) { preset in
                    Button(time(preset)) {
                        seconds = preset
                    }
                }
                if allowsAuto, minimum == Draft.durations.lowerBound {
                    Divider()
                    Button(Localizations.Studio.auto) {
                        seconds = 0
                    }
                }
            } label: {
                Text(displayTime)
                    .monospacedDigit()
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Stepper(
                Localizations.Studio.duration,
                value: Binding(get: { selected }, set: { seconds = $0 }),
                in: minimum...Draft.durations.upperBound
            )
            .labelsHidden()
        }
    }

    private func time(_ value: Int) -> String {
        String(format: "%d:%02d", value / 60, value % 60)
    }

}
