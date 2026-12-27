// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct StudioFooter: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    @State private var position: TimeInterval = .zero

    // MARK: - Layout
    var body: some View {
        if let message = model.state.failure {
            Text(message)
                .foregroundStyle(Colors.failure.color)
                .textSelection(.enabled)
                .padding(Margin.x6)
        }
        if model.state.busy {
            Divider()
            HStack(alignment: .progressCenter, spacing: Margin.x8) {
                VStack(alignment: .leading, spacing: Margin.x3) {
                    Text(model.state.status).font(.headline)
                    ProgressView(value: model.state.progress.map { Double($0.completed) / Double($0.total) })
                        .progressViewStyle(.linear)
                        .alignmentGuide(.progressCenter) { $0[VerticalAlignment.center] }
                    if let progress = model.state.progress {
                        HStack {
                            Text("\(progress.completed)/\(progress.total)")
                            if let remaining = model.state.remaining {
                                Text(Localizations.Stage.remaining(remaining))
                            }
                            Spacer()
                            if progress.memory > 0 {
                                Text(ByteCountFormatter.string(fromByteCount: progress.memory, countStyle: .memory))
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                }
                Button(Localizations.Studio.cancel, action: model.cancel)
                    .disabled(model.state.cancelling)
            }
            .padding(Margin.x8)
        }
        if let song = model.state.current {
            Divider()
            HStack(spacing: Margin.x6) {
                Button {
                    model.play(song)
                } label: {
                    Image(systemName: model.state.playing ? "pause.circle.fill" : "play.circle.fill").font(.largeTitle)
                }
                .help(Localizations.Studio.play)
                Text(song.title).lineLimit(1).frame(maxWidth: 160, alignment: .leading)
                WaveformView(peaks: model.peaks, fraction: position / max(1, model.state.duration)) { fraction in
                    model.seek(fraction * model.state.duration)
                }
                Text("\(time(position)) / \(time(model.state.duration))")
                    .monospacedDigit()
                Button {
                    model.export(song)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .help(Localizations.Studio.export)
                TrashSongButton(model: model, song: song)
            }
            .buttonStyle(.borderless)
            .padding(Margin.x8)
            .background(.bar)
            .onReceive(model.playbackPosition) { value in
                position = value
            }
        }
    }

    private func time(_ seconds: TimeInterval) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }

}

private extension VerticalAlignment {

    enum ProgressCenter: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[VerticalAlignment.center]
        }
    }

    static let progressCenter = VerticalAlignment(ProgressCenter.self)

}
