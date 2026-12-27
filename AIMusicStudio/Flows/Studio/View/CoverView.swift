// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct CoverView: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @State var selection: Revision
    @ObservedObject var model: StudioViewModel
    @State private var invalidFile = false
    @State private var importing = false

    // MARK: - Computed properties
    private var needsEngine: Bool {
        model.state.installed.contains(.yue) == false
    }

    private var needsTranscriber: Bool {
        selection.cover.source == .audio && model.state.transcriptionReady == false
    }

    private var action: String {
        needsTranscriber || needsEngine ? Localizations.Cover.download : Localizations.Cover.create
    }

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            HStack {
                Text(Localizations.Cover.title).font(.title2.bold())
                Text(selection.source.title)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Label(MusicModel.yue.title, systemImage: "cpu")
            }
            Text(selection.source.draft.instrumental ? Localizations.Cover.instrumental : Localizations.Cover.note)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            score
            VStack(alignment: .leading, spacing: Margin.x3) {
                Text(Localizations.Cover.style).font(.headline)
                TextEditor(text: $selection.cover.style)
                    .scrollContentBackground(.hidden)
                    .font(.body)
                    .padding(Margin.x4)
                    .frame(height: Margin.x(54))
                    .background(Colors.cardBackground.color, in: RoundedRectangle(cornerRadius: Margin.x6))
                    .accessibilityLabel(Localizations.Cover.style)
            }
            Grid(alignment: .leading, horizontalSpacing: Margin.x8, verticalSpacing: Margin.x6) {
                GridRow {
                    Text(Localizations.Studio.duration)
                    DurationView(seconds: $selection.duration, allowsAuto: false)
                }
                GridRow {
                    Text(Localizations.Studio.quality)
                    Picker(Localizations.Studio.quality, selection: $selection.steps) {
                        Text(Localizations.Studio.fast).tag(12)
                        Text(Localizations.Studio.standard).tag(30)
                        Text(Localizations.Studio.high).tag(60)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
                GridRow {
                    Text(Localizations.Studio.seed)
                    seedControls
                }
            }
            if needsEngine {
                Label(Localizations.Cover.models, systemImage: "arrow.down.circle")
            }
            if needsTranscriber {
                Label(Localizations.Cover.transcriber, systemImage: "arrow.down.circle")
            }
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(action) {
                    model.revise(selection)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(importing || selection.valid == false || model.state.busy)
            }
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(280))
        .task {
            let initial = selection.duration
            let length = await model.coverDuration(selection.source)
            if selection.duration == initial, Task.isCancelled == false {
                selection.duration = length
            }
        }
    }

    private var score: some View {
        VStack(alignment: .leading, spacing: Margin.x4) {
            Picker(Localizations.Cover.score, selection: $selection.cover.source) {
                Text(Localizations.Cover.audio).tag(CoverOptions.Source.audio)
                if selection.source.draft.engine == .yue && selection.source.draft.mode == .auto {
                    Text(Localizations.Cover.saved).tag(CoverOptions.Source.saved)
                }
                Text(Localizations.Cover.file).tag(CoverOptions.Source.file)
            }
            .pickerStyle(.segmented)
            if selection.cover.source == .file {
                HStack {
                    Button(Localizations.Cover.choose) {
                        Task {
                            importing = true
                            defer {
                                importing = false
                            }
                            do {
                                if let (name, data) = try await model.importScore() {
                                    selection.cover.filename = name
                                    selection.cover.notation = data
                                    invalidFile = false
                                }
                            } catch {
                                selection.cover.filename = nil
                                selection.cover.notation = nil
                                invalidFile = true
                            }
                        }
                    }
                    .disabled(importing)
                    if let name = selection.cover.filename {
                        Text(name).lineLimit(1).truncationMode(.middle)
                    }
                }
                if invalidFile {
                    Text(Localizations.Cover.invalid)
                        .font(.caption)
                        .foregroundStyle(Colors.failure.color)
                }
            }
        }
    }

    private var seedControls: some View {
        HStack {
            TextField(Localizations.Studio.seed, text: $selection.cover.seed)
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .frame(width: Margin.x(62))
            Button {
                selection.cover.seed = String(UInt32.random(in: .min ... .max))
            } label: {
                Image(systemName: "dice")
            }
            .accessibilityLabel(Localizations.Studio.roll)
            if UInt32(selection.cover.seed) == nil {
                Text(Localizations.Studio.invalidSeed)
                    .font(.caption)
                    .foregroundStyle(Colors.failure.color)
            }
        }
    }

}
