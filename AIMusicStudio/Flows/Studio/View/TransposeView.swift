// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct TransposeView: View {

    // MARK: - Properties
    @Binding var shift: Transposition
    let instrumental: Bool

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x3) {
            HStack(spacing: Margin.x5) {
                Text(Localizations.Transpose.title)
                Picker(Localizations.Transpose.target, selection: $shift.target) {
                    Text(Localizations.Transpose.all).tag(Transposition.Target.all)
                    Text(Localizations.Transpose.vocal).tag(Transposition.Target.vocal)
                        .disabled(instrumental)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                Picker(Localizations.Transpose.unit, selection: $shift.semitones) {
                    ForEach(Transposition.range, id: \.self) { value in
                        Text(value > 0 ? "+\(value)" : String(value)).tag(value)
                    }
                }
                .labelsHidden()
                .monospacedDigit()
                .frame(width: Margin.x(34))
                Stepper(Localizations.Transpose.unit, value: $shift.semitones, in: Transposition.range)
                    .labelsHidden()
                    .fixedSize()
            }
            Text(shift.target == .vocal && shift.semitones % 12 != 0 ? Localizations.Transpose.warning : Localizations.Transpose.hint)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

}
