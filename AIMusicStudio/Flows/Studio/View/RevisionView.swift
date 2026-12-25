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
        extending ? selection.source.draft.extendTitle : Localizations.Studio.remaster
    }

    private var note: String {
        if selection.source.draft.engine == .yue {
            return extending ? Localizations.Studio.continueNote : Localizations.Studio.yueRemaster
        }
        return extending ? Localizations.Studio.extendNote : Localizations.Studio.remasterNote
    }

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            Text(title).font(.title2.bold())
            HStack {
                Text(selection.source.title)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Label("\(Localizations.Studio.seed) \(String(selection.source.draft.resolvedSeed))", systemImage: "lock.fill")
                    .foregroundStyle(.secondary)
            }
            Text(note)
                .fixedSize(horizontal: false, vertical: true)
            if extending {
                Text(Localizations.Studio.duration).font(.headline)
                DurationView(seconds: $selection.duration, minimum: selection.source.length + 1)
            }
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

}

extension Draft {

    var extendTitle: String {
        engine == .yue ? Localizations.Studio.continueSong : Localizations.Studio.extend
    }

    var qualityTitle: String {
        switch steps {
        case 12:
            return Localizations.Studio.fast
        case 60:
            return Localizations.Studio.high
        default:
            return Localizations.Studio.standard
        }
    }

}
