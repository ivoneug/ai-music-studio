// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct ReferenceControl: View {

    @ObservedObject var model: StudioViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x3) {
            HStack(spacing: Margin.x5) {
                Button(action: model.chooseReference) {
                    Label(Localizations.Reference.title, systemImage: "waveform.badge.plus")
                }
                if let reference = model.reference {
                    Button(action: model.editReference) {
                        HStack {
                            Text(reference.source.name).lineLimit(1).truncationMode(.middle)
                            Text(reference.info.mode.title)
                            Text(reference.info.time).monospacedDigit()
                        }
                    }
                    .buttonStyle(.borderless)
                    .help(Localizations.Reference.edit)
                    Spacer()
                    Button {
                        model.applyReference(nil)
                    } label: {
                        Label(Localizations.Reference.remove, systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help(Localizations.Reference.remove)
                } else {
                    Text(Localizations.Reference.hint).foregroundStyle(.secondary)
                }
            }
            if model.referenceFits == false {
                Text(Localizations.Reference.longer).foregroundStyle(Colors.failure.color)
            }
        }
        .sheet(item: $model.referenceSheet, onDismiss: model.stopSelection) { form in
            ReferenceView(model: model, form: form)
        }
    }

}

private struct ReferenceView: View {

    @ObservedObject var model: StudioViewModel
    let form: ReferenceSheet
    @Environment(\.dismiss) private var dismiss
    @State private var source: ReferenceSource?
    @State private var section = SectionSelection()
    @State private var mode = ReferenceInfo.Mode.full
    @State private var failure: String?
    private typealias Copy = Localizations.Reference

    private var info: ReferenceInfo {
        ReferenceInfo(mode: mode, range: section.range)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            Text(Copy.title).font(.title2.bold())
            Text(form.existing?.source.name ?? form.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
            if let source {
                selection(source)
                Picker(Copy.title, selection: $mode) {
                    ForEach(ReferenceInfo.Mode.allCases, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                Text(mode.hint).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if info.fits(model.draft.targetDuration) == false {
                    Text(Copy.longer).foregroundStyle(Colors.failure.color)
                }
            } else if let failure {
                Text(failure).foregroundStyle(Colors.failure.color)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(Localizations.Copy.apply) {
                    if let source {
                        model.applyReference(AudioReference(source: source, info: info))
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(source == nil)
            }
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(284))
        .task {
            do {
                if let existing = form.existing {
                    section.range = existing.info.range
                    mode = existing.info.mode
                    source = existing.source
                } else {
                    let input = try await model.readReference(form.url)
                    try Task.checkCancellation()
                    section.range = 0..<input.frames
                    source = input
                }
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    private func selection(_ source: ReferenceSource) -> some View {
        let playing = model.state.previewing != nil
        return VStack(spacing: Margin.x5) {
            SectionWaveform(
                section: $section, music: source.music, preview: model.state.previewing,
                position: model.state.previewTime, frameLimit: source.frames
            )
            .onChange(of: section.range) { _, _ in
                model.stopSelection()
            }
            HStack {
                Button {
                    model.previewReference(AudioReference(source: source, info: info))
                } label: {
                    Label(Copy.preview, systemImage: playing ? "stop.fill" : "play.fill")
                }
                Text(info.time).monospacedDigit()
                Spacer()
                Button(Copy.all) {
                    section.range = 0..<source.frames
                }
            }
        }
    }

}
