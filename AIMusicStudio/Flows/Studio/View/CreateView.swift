// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct CreateView: View {

    // MARK: - Nested types
    private enum Field: Hashable {
        case title
        case style
        case lyrics
        case seed
    }

    // MARK: - Properties
    @FocusState private var focusedField: Field?
    @ObservedObject var model: StudioViewModel

    // MARK: - Layout
    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                form
                    .frame(minHeight: geometry.size.height, alignment: .top)
                    .background(dismissArea)
            }
        }
        .onExitCommand {
            focusedField = nil
        }
        .onChange(of: model.state.busy) { _, busy in
            if busy {
                focusedField = nil
            }
        }
        .safeAreaInset(edge: .bottom, spacing: .zero) {
            if model.state.busy == false {
                generateButton
                    .padding(.vertical, Margin.x8)
                    .background(dismissArea)
                    .background(.bar)
                    .overlay(alignment: .top) {
                        Divider()
                    }
            }
        }
    }

    private var dismissArea: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField = nil
            }
            .accessibilityHidden(true)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Margin.x10) {
            if let source = model.copiedSong {
                sourceSummary(source)
                    .disabled(model.state.busy)
            }
            HStack {
                TextField(Localizations.Studio.title, text: $model.draft.title)
                    .font(.title2.weight(.semibold))
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .title)
                if model.state.catalog.projects.isEmpty == false {
                    ProjectPicker(
                        destination: Binding(get: { model.destination }, set: model.chooseDestination),
                        catalog: model.state.catalog,
                        source: model.copiedSong
                    )
                    .frame(maxWidth: Margin.x(128))
                }
            }
            .disabled(model.state.busy)
            VStack(alignment: .leading, spacing: Margin.x4) {
                Text(Localizations.Studio.style).font(.headline)
                editor($model.draft.style, field: .style, placeholder: Localizations.Studio.example, height: 96)
            }
            VStack(alignment: .leading, spacing: Margin.x4) {
                HStack {
                    Text(Localizations.Studio.lyrics).font(.headline)
                    Spacer()
                    Toggle(Localizations.Studio.instrumental, isOn: $model.draft.instrumental)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .disabled(model.state.busy)
                }
                if model.draft.instrumental == false {
                    editor($model.draft.lyrics, field: .lyrics, placeholder: Localizations.Studio.verse, height: 156)
                }
            }
            if model.draft.engine == .yue && model.preservation == .off {
                ReferenceControl(model: model)
                    .disabled(model.state.busy)
            }
            Grid(alignment: .leading, horizontalSpacing: Margin.x10, verticalSpacing: Margin.x7) {
                GridRow {
                    Text(Localizations.Studio.duration)
                    DurationView(seconds: $model.draft.duration)
                }
                if model.draft.engine == .yue && model.reference == nil {
                    GridRow {
                        Text(Localizations.Studio.composition)
                        composition
                    }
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
                GridRow {
                    Text(Localizations.Studio.seed)
                    seedControls
                }
            }
            .disabled(model.state.busy)
        }
        .frame(maxWidth: 760)
        .padding(Margin.x16)
        .frame(maxWidth: .infinity)
    }

    private var composition: some View {
        HStack(spacing: Margin.x4) {
            Picker(Localizations.Studio.composition, selection: Binding(
                get: { model.preservation.mode ?? model.draft.mode },
                set: { model.draft.mode = $0 }
            )) {
                ForEach(Composition.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(model.preservation != .off)
            ModeHelpButton(title: Localizations.Studio.modeHelp) {
                ForEach(Composition.allCases, id: \.self) { mode in
                    ModeExplanation(title: mode.title, detail: mode.explanation)
                }
            }
        }
        .help(Localizations.Studio.compositionHelp)
    }

    private func sourceSummary(_ source: Song) -> some View {
        Button(action: model.editCopy) {
            HStack(spacing: Margin.x5) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: Margin.x2) {
                    Text(Localizations.Copy.from(source.title))
                        .font(.headline)
                        .lineLimit(1)
                    HStack(spacing: Margin.x4) {
                        Text(model.preservation == .off ? Localizations.Copy.settingsOnly : model.preservation.title)
                        if model.preservation != .off {
                            Text("·")
                            Text(model.score.source.title)
                        }
                        if model.shift.semitones != 0 {
                            Text("·")
                            Text(model.shift.target == .all ? Localizations.Transpose.all : Localizations.Transpose.vocal)
                            Text(String(format: "%+d", model.shift.semitones)).monospacedDigit()
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "slider.horizontal.3")
                    .foregroundStyle(Color.accentColor)
            }
            .padding(Margin.x6)
            .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: Margin.x6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Localizations.Copy.settings)
    }

    private var seedControls: some View {
        VStack(alignment: .leading, spacing: Margin.x3) {
            HStack(spacing: Margin.x5) {
                TextField(Localizations.Studio.seed, text: Binding(get: { model.seed.text }, set: model.enterSeed))
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .seed)
                    .monospacedDigit()
                    .frame(width: Margin.x(62))
                    .disabled(model.seed.locked)
                Button {
                    focusedField = nil
                    model.rollSeed()
                } label: {
                    Image(systemName: "dice")
                }
                .disabled(model.seed.locked)
                .accessibilityLabel(Localizations.Studio.roll)
                .help(Localizations.Studio.roll)
                Button {
                    focusedField = nil
                    model.toggleSeed()
                } label: {
                    Image(systemName: model.seed.locked ? "lock.fill" : "lock.open")
                }
                .accessibilityLabel(model.seed.locked ? Localizations.Studio.unlock : Localizations.Studio.lock)
                .help(model.seed.locked ? Localizations.Studio.unlock : Localizations.Studio.lock)
                .disabled(model.seed.value == nil)
                Text(model.seed.locked ? Localizations.Studio.locked : Localizations.Studio.random)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            if model.seed.value == nil {
                Text(Localizations.Studio.invalidSeed)
                    .font(.caption)
                    .foregroundStyle(Colors.failure.color)
            }
        }
    }

    private var generateButton: some View {
        Button {
            focusedField = nil
            if model.state.ready {
                model.generate()
            } else {
                model.install()
            }
        } label: {
            Label(model.state.ready ? Localizations.Studio.generate : model.draft.engine.installTitle, systemImage: "waveform")
                .font(.headline)
                .padding(.horizontal, Margin.x12)
                .padding(.vertical, Margin.x3)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .frame(maxWidth: .infinity)
        .disabled(model.state.ready && (model.draft.isValid == false || model.referenceFits == false || model.seed.value == nil))
    }

    private func editor(_ text: Binding<String>, field: Field, placeholder: String, height: CGFloat) -> some View {
        Group {
            if model.state.busy {
                ScrollView {
                    Text(verbatim: text.wrappedValue)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Margin.x3)
                }
            } else {
                TextEditor(text: text)
                    .focused($focusedField, equals: field)
                    .scrollContentBackground(.hidden)
            }
        }
        .font(.body)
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
