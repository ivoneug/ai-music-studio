// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct ReinterpretView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    let source: Song
    @State private var section = SectionSelection()
    @State private var prompt = String.empty
    @State private var seed = SeedSelection()
    @State private var fade = SectionEdit.defaultFade
    @State private var selected: Int?
    @State private var discarding = false
    @FocusState private var typing: Bool
    private typealias Copy = Localizations.Edit

    // MARK: - Computed properties
    private var state: StudioState {
        model.state
    }

    private var range: Range<Int> {
        section.range
    }

    private var take: SectionTake? {
        guard let selected else {
            return nil
        }
        let index = selected - (state.history.count - state.takes.count)
        return state.takes.indices.contains(index) ? state.takes[index] : nil
    }

    private var edit: SectionEdit? {
        guard let value = seed.value else {
            return nil
        }
        return SectionEdit(range: range, prompt: prompt, seed: value, fade: fade)
    }

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            HStack {
                VStack(alignment: .leading) {
                    Text(Copy.title).font(.title2.bold())
                    Text(source.title).lineLimit(1).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    model.audition(source.audio)
                } label: {
                    playbackLabel(Copy.original, url: source.audio)
                }
                .disabled(state.busy)
            }
            if let music = model.music {
                selection(music)
                    .disabled(state.busy)
                input(music)
                    .disabled(state.busy)
                if state.busy {
                    progress
                }
            } else if state.failure == nil {
                ProgressView(Copy.analyzing).frame(maxWidth: .infinity)
            }
            if let failure = state.failure {
                Text(failure).foregroundStyle(Colors.failure.color).lineLimit(3).textSelection(.enabled)
            }
            Divider()
            actions
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(345))
        .task {
            if model.music == nil {
                await model.prepareEditor(source)
            }
            if let music = model.music {
                section.restore(source.edit?.range ?? range, limit: music.lastFrame)
                prompt = source.edit?.prompt ?? source.draft.style
                seed.enter(String(source.edit?.seed ?? source.draft.resolvedSeed))
                fade = source.edit?.fade ?? fade
                if let originalEdit = source.edit {
                    selected = state.history.lastIndex { $0.range == range && $0.prompt == prompt && $0.seed == originalEdit.seed }
                }
            }
        }
        .onChange(of: state.takes.count) { _, total in
            if total > 0 {
                selected = state.history.indices.last
            }
        }
        .onChange(of: range) { _, _ in
            model.stopSelection()
            stopTake()
        }
        .alert(Copy.discard, isPresented: $discarding) {
            Button(Copy.discardAction, role: .destructive, action: model.closeEditor)
            Button(Localizations.Studio.cancel, role: .cancel) {}
        }
    }

    private func selection(_ music: MusicAnalysis) -> some View {
        VStack(alignment: .leading, spacing: Margin.x5) {
            HStack {
                boundary(start: true, music: music)
                boundary(start: false, music: music)
                Spacer()
                if music.bpm != nil {
                    Button(Copy.snap) {
                        section.snap(music)
                    }
                    .controlSize(.small)
                }
                Text(seconds(music.duration)).foregroundStyle(.secondary).monospacedDigit()
            }
            HStack(spacing: Margin.x5) {
                selectionButton
                SectionWaveform(section: $section, music: music, preview: state.previewing, position: state.previewTime)
            }
            Text(Copy.hint).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var selectionButton: some View {
        let playing = state.previewing == .selection(source.audio, range)
        let title = playing ? Copy.stop : Copy.playSelection
        return Button {
            model.playSelection(range)
        } label: {
            Label(title, systemImage: playing ? "stop.circle.fill" : "play.circle.fill")
                .labelStyle(.iconOnly)
                .font(.title)
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private func boundary(start: Bool, music: MusicAnalysis) -> some View {
        let label = start ? Copy.start : Copy.duration
        let value = start ? range.lowerBound : range.count
        let bounds = start ? 0...(music.lastFrame - range.count) : SectionEdit.rate...(music.lastFrame - range.lowerBound)
        let binding = Binding(get: { value }, set: { newValue in
            section.adjustingStart = start
            if start {
                section.relocate(start: newValue, limit: music.lastFrame)
            } else {
                section.move(to: range.lowerBound + newValue, limit: music.lastFrame)
            }
        })
        return HStack {
            Button {
                section.adjustingStart = start
            } label: {
                Text(label).font(.headline)
                    .foregroundStyle(section.adjustingStart == start ? Color.accentColor : Color.primary)
            }
            .buttonStyle(.plain)
            Text(seconds(time(value))).monospacedDigit()
            Stepper(label, value: binding, in: bounds).labelsHidden()
        }
    }

    private func input(_ music: MusicAnalysis) -> some View {
        VStack(alignment: .leading, spacing: Margin.x5) {
            HStack {
                Text(Copy.prompt).font(.headline)
                Spacer()
                history(music)
            }
            Group {
                if state.busy {
                    ScrollView {
                        Text(verbatim: prompt)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, Margin.x3)
                    }
                } else {
                    TextEditor(text: $prompt)
                        .scrollContentBackground(.hidden)
                        .focused($typing)
                }
            }
            .font(.body)
            .frame(height: Margin.x(43))
            .padding(Margin.x4)
            .background(Colors.cardBackground.color, in: RoundedRectangle(cornerRadius: Margin.x5))
            .overlay {
                RoundedRectangle(cornerRadius: Margin.x5)
                    .stroke(typing ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .accessibilityLabel(Copy.prompt)
            HStack {
                if music.description.isEmpty == false {
                    Label("≈ \(music.description)", systemImage: "metronome")
                        .foregroundStyle(.secondary)
                        .help(Copy.estimate)
                }
                Spacer()
                seedControls
                Button(Copy.generate) {
                    typing = false
                    if let edit {
                        model.reinterpret(edit)
                    }
                }
                .disabled(edit?.valid != true)
                .buttonStyle(.borderedProminent)
            }
            HStack {
                Text(Copy.fade)
                Slider(value: Binding(get: { fade }, set: { fade = ($0 * 100).rounded() / 100 }), in: 0...1)
                    .accessibilityLabel(Copy.fade)
                    .onChange(of: fade) { _, _ in
                        stopTake()
                    }
                Text(seconds(fade)).monospacedDigit()
            }
        }
    }

    private var seedControls: some View {
        HStack {
            Text(Localizations.Studio.seed)
                .fixedSize(horizontal: true, vertical: false)
            TextField(Localizations.Studio.seed, text: Binding(get: { seed.text }, set: { seed.enter($0) }))
                .monospacedDigit()
                .frame(width: Margin.x(56))
                .foregroundStyle(seed.value == nil ? Colors.failure.color : Color.primary)
            Button {
                seed.roll()
            } label: {
                Image(systemName: "dice")
            }
            .help(Localizations.Studio.roll)
            Button {
                seed.enter(String(source.draft.resolvedSeed))
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .help(Copy.resetSeed)
            .disabled(seed.value == source.draft.resolvedSeed)
        }
    }

    private func history(_ music: MusicAnalysis) -> some View {
        Menu {
            Button(Copy.original) {
                stopTake()
                selected = nil
                prompt = source.draft.style
                seed.enter(String(source.draft.resolvedSeed))
            }
            Divider()
            ForEach(state.history.indices.reversed(), id: \.self) { index in
                let entry = state.history[index]
                Button {
                    stopTake()
                    selected = index
                    section.restore(entry.range, limit: music.lastFrame)
                    prompt = entry.prompt
                    seed.enter(String(entry.seed))
                    fade = entry.fade
                } label: {
                    Text("\(Copy.take(index + 1)) · \(String(entry.seed)) · \(String(entry.prompt.prefix(48)))")
                }
            }
        } label: {
            Text(Copy.history + " · " + (selected.map { Copy.take($0 + 1) } ?? Copy.original))
        }
        .fixedSize()
        .controlSize(.small)
    }

    private var progress: some View {
        HStack {
            Text(state.status).foregroundStyle(.secondary)
            ProgressView(value: state.progress.map { Double($0.completed) / Double($0.total) })
                .progressViewStyle(.linear)
        }
    }

    private var actions: some View {
        HStack {
            if state.busy {
                Spacer()
                Button(Localizations.Studio.cancel, action: model.cancel)
                    .disabled(state.cancelling)
                    .keyboardShortcut(.cancelAction)
            } else {
                Button(Copy.close) {
                    if state.takes.isEmpty {
                        model.closeEditor()
                    } else {
                        discarding = true
                    }
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                if let take {
                    Button {
                        model.apply(take, fade: fade, save: false)
                    } label: {
                        playbackLabel(Copy.preview, url: take.preview)
                    }
                    Button(Copy.save) {
                        model.apply(take, fade: fade, save: true)
                    }
                    .disabled(matches(take) == false)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    // MARK: - Private methods
    private func matches(_ take: SectionTake) -> Bool {
        take.edit.range == range && take.edit.prompt == prompt && take.edit.seed == seed.value
    }

    private func stopTake() {
        if case .full(let url) = state.previewing, url != source.audio {
            model.audition(url)
        }
    }

    private func time(_ frames: Int) -> Double {
        Double(frames) / Double(SectionEdit.rate)
    }

    private func seconds(_ value: Double) -> String {
        Copy.seconds(value.formatted(.number.precision(.fractionLength(2))))
    }

    private func playbackLabel(_ title: String, url: URL) -> some View {
        let playing = state.previewing == .full(url)
        return Label(playing ? Copy.stop : title, systemImage: playing ? "stop.fill" : "play.fill")
    }

}
