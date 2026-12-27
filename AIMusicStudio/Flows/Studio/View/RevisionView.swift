// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct RevisionView: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @State var selection: Revision
    let submit: (Revision) -> Void

    // MARK: - Computed properties
    private var extending: Bool {
        selection.kind == .extend
    }

    private var title: String {
        selection.kind.title(for: selection.source.draft)
    }

    private var note: String {
        if selection.kind == .rerender {
            return Localizations.Studio.rerenderNote
        }
        if selection.source.draft.engine == .yue {
            return extending ? Localizations.Studio.continueNote : Localizations.Studio.yueRemaster
        }
        return extending ? Localizations.Studio.extendNote : Localizations.Studio.remasterNote
    }

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            Text(title).font(.title2.bold())
            VStack(alignment: .leading, spacing: Margin.x3) {
                Text(selection.source.title)
                    .font(.headline)
                    .lineLimit(1)
                Label(selection.source.draft.seedLabel, systemImage: "lock.fill")
                    .font(.caption.monospacedDigit())
                    .textSelection(.enabled)
                    .foregroundStyle(.secondary)
            }
            Text(note)
                .fixedSize(horizontal: false, vertical: true)
            if extending {
                Text(Localizations.Studio.duration).font(.headline)
                DurationView(seconds: $selection.duration, minimum: selection.source.length + 1)
            }
            if selection.kind == .rerender {
                acousticControls
            } else {
                Picker(Localizations.Studio.quality, selection: $selection.steps) {
                    if extending {
                        Text(Localizations.Studio.fast).tag(12)
                    }
                    if extending || selection.source.draft.steps < 30 {
                        Text(Localizations.Studio.standard).tag(30)
                    }
                    Text(Localizations.Studio.high).tag(60)
                }
                .pickerStyle(.segmented)
            }
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(title) {
                    submit(selection)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selection.valid == false)
            }
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(240))
    }

    private var acousticControls: some View {
        VStack(alignment: .leading, spacing: Margin.x4) {
            HStack {
                Text(Localizations.Studio.acousticSeed)
                TextField(Localizations.Studio.acousticSeed, text: $selection.acousticSeed)
                    .labelsHidden()
                    .monospacedDigit()
                    .textFieldStyle(.roundedBorder)
                Button {
                    selection.rollAcousticSeed()
                } label: {
                    Image(systemName: "dice")
                }
                .accessibilityLabel(Localizations.Studio.roll)
                .help(Localizations.Studio.roll)
            }
            if selection.valid == false {
                Text(UInt32(selection.acousticSeed) == nil ? Localizations.Studio.invalidSeed : Localizations.Studio.sameSeed)
                    .foregroundStyle(Colors.failure.color)
                    .font(.caption)
            }
        }
    }

}

extension Revision.Kind {

    func title(for draft: Draft) -> String {
        switch self {
        case .extend:
            return draft.extendTitle
        case .remaster:
            return Localizations.Studio.remaster
        case .cover:
            return Localizations.Cover.title
        case .rerender:
            return Localizations.Studio.rerender
        }
    }

}

extension Draft {

    var seedLabel: String {
        let label = "\(Localizations.Studio.seed) \(String(resolvedSeed))"
        guard acousticSeed != nil else {
            return label
        }
        return "\(label) · \(Localizations.Studio.acousticSeed) \(String(renderSeed))"
    }

    var extendTitle: String {
        engine == .yue ? Localizations.Studio.continueSong : Localizations.Studio.extend
    }

    var qualityTitle: String {
        switch qualitySteps {
        case 12:
            return Localizations.Studio.fast
        case 60:
            return Localizations.Studio.high
        default:
            return Localizations.Studio.standard
        }
    }

}
