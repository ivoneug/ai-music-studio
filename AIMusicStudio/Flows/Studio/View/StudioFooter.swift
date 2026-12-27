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
            if let pair = model.state.comparison {
                HStack(spacing: Margin.x5) {
                    versionButton("A", id: pair.first)
                    versionButton("B", id: pair.second)
                    Button(action: model.endComparison) {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .help(Localizations.Library.end)
                }
                .padding(.horizontal, Margin.x8)
                .padding(.top, Margin.x6)
            }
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

    @ViewBuilder
    private func versionButton(_ label: String, id: UUID) -> some View {
        if let version = model.state.songs.first(where: { $0.id == id }) {
            let active = model.state.current?.id == id
            Button {
                model.listen(id)
            } label: {
                HStack {
                    Text(label).bold()
                    Text(version.title).lineLimit(1)
                    Spacer()
                    Text(version.draft.qualityTitle).font(.caption)
                    Image(systemName: active ? "speaker.wave.2.fill" : "speaker")
                }
                .foregroundStyle(active ? Color.accentColor : Color.secondary)
                .padding(.horizontal, Margin.x4)
                .padding(.vertical, Margin.x3)
                .background(Color.accentColor.opacity(active ? 0.13 : 0), in: RoundedRectangle(cornerRadius: Margin.x4))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(version.title + " · " + version.draft.seedLabel)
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
