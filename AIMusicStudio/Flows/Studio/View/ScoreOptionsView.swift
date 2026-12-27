// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct ScoreOptionsView: View {

    // MARK: - Properties
    @Binding var score: ScoreOptions
    @Binding var importing: Bool
    let song: Song
    let instrumental: Bool
    @ObservedObject var model: StudioViewModel
    @State private var invalidFile = false

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x5) {
            Group {
                Picker(Localizations.Cover.score, selection: $score.source) {
                    Text(Localizations.Cover.audio).tag(ScoreOptions.Source.audio)
                    if song.hasScore(for: score.preservation.mode ?? .melody) {
                        Text(Localizations.Cover.saved).tag(ScoreOptions.Source.saved)
                    }
                    Text(Localizations.Cover.file).tag(ScoreOptions.Source.file)
                }
                .pickerStyle(.segmented)
                if score.source == .file && score.preservation != .off {
                    filePicker
                }
                TransposeView(shift: $score.shift, instrumental: instrumental)
            }
            .disabled(score.preservation == .off)
            if score.transcribes {
                Label(Localizations.Preserve.transcribe, systemImage: "waveform")
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
                if model.state.transcriptionReady == false {
                    Label(Localizations.Cover.transcriber, systemImage: "arrow.down.circle")
                        .font(.caption)
                }
            }
        }
        .disabled(importing)
    }

    private var filePicker: some View {
        VStack(alignment: .leading, spacing: Margin.x3) {
            HStack {
                Button(Localizations.Cover.choose) {
                    Task {
                        importing = true
                        defer {
                            importing = false
                        }
                        do {
                            if let (name, data) = try await model.importScore() {
                                score.filename = name
                                score.notation = data
                                invalidFile = false
                            }
                        } catch {
                            score.filename = nil
                            score.notation = nil
                            invalidFile = true
                        }
                    }
                }
                if let name = score.filename {
                    Text(name).lineLimit(1).truncationMode(.middle)
                }
            }
            if invalidFile || (score.notation != nil && score.valid(for: song) == false) {
                Text(Localizations.Cover.invalid)
                    .font(.caption)
                    .foregroundStyle(Colors.failure.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

}
