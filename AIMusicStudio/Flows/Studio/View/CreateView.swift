// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct CreateView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel

    // MARK: - Layout
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Margin.x10) {
                TextField(Localizations.Studio.title, text: $model.draft.title)
                    .font(.title2.weight(.semibold))
                    .textFieldStyle(.plain)
                VStack(alignment: .leading, spacing: Margin.x4) {
                    Text(Localizations.Studio.style).font(.headline)
                    editor($model.draft.style, placeholder: Localizations.Studio.example, height: 96)
                }
                VStack(alignment: .leading, spacing: Margin.x4) {
                    HStack {
                        Text(Localizations.Studio.lyrics).font(.headline)
                        Spacer()
                        Toggle(Localizations.Studio.instrumental, isOn: $model.draft.instrumental)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                    if model.draft.instrumental == false {
                        editor($model.draft.lyrics, placeholder: Localizations.Studio.verse, height: 156)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: Margin.x10, verticalSpacing: Margin.x7) {
                    GridRow {
                        Text(Localizations.Studio.duration)
                        DurationView(seconds: $model.draft.duration)
                    }
                    GridRow {
                        Text(Localizations.Studio.quality)
                        Picker(Localizations.Studio.quality, selection: $model.draft.steps) {
                            Text(Localizations.Studio.fast).tag(12)
                            Text(Localizations.Studio.standard).tag(30)
                            Text(Localizations.Studio.high).tag(60)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
            }
            .frame(maxWidth: 760)
            .padding(Margin.x16)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: .zero) {
            if model.state.busy == false {
                generateButton
                    .padding(.vertical, Margin.x8)
                    .background(.bar)
                    .overlay(alignment: .top) {
                        Divider()
                    }
            }
        }
    }

    private var generateButton: some View {
        Button {
            if model.state.ready {
                model.generate()
            } else {
                model.install()
            }
        } label: {
            Label(model.state.ready ? Localizations.Studio.generate : Localizations.Studio.install, systemImage: "waveform")
                .font(.headline)
                .padding(.horizontal, Margin.x12)
                .padding(.vertical, Margin.x3)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .frame(maxWidth: .infinity)
        .disabled(model.state.ready && model.draft.isValid == false)
    }

    private func editor(_ text: Binding<String>, placeholder: String, height: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .frame(height: height)
            .overlay(alignment: .topLeading) {
                if text.wrappedValue.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, Margin.x3)
                        .allowsHitTesting(false)
                }
            }
            .padding(Margin.x6)
            .background(Colors.cardBackground.color, in: RoundedRectangle(cornerRadius: Margin.x6))
    }

}
