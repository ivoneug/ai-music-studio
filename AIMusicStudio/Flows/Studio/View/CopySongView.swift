// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct CopySongView: View {

    // MARK: - Properties
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State var options: CopyOptions
    @ObservedObject var model: StudioViewModel

    // MARK: - Layout
    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            VStack(alignment: .leading, spacing: Margin.x3) {
                Text(options.editing ? Localizations.Copy.settings : Localizations.Copy.title)
                    .font(.title2.bold())
                Label(options.source.title, systemImage: "music.note")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            VStack(alignment: .leading, spacing: Margin.x3) {
                HStack(spacing: Margin.x4) {
                    Text(Localizations.Preserve.title).font(.headline)
                    ModeHelpButton(title: Localizations.Preserve.help) {
                        ForEach(Preservation.allCases, id: \.self) { option in
                            ModeExplanation(title: option.title, detail: option.explanation)
                        }
                    }
                }
                Picker(Localizations.Preserve.title, selection: $options.score.preservation) {
                    ForEach(Preservation.allCases, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .onChange(of: options.score.preservation) { _, value in
                    if let mode = value.mode, options.score.source == .saved, options.source.hasScore(for: mode) == false {
                        options.score.source = .audio
                    }
                }
            }
            .disabled(importing)
            ScoreOptionsView(
                score: $options.score,
                importing: $importing,
                song: options.source,
                instrumental: options.instrumental,
                model: model
            )
            if options.score.preservation != .off && options.engine != .yue {
                Label(Localizations.Copy.switchEngine, systemImage: "cpu")
            }
            if model.state.projectsReady {
                HStack {
                    if options.creatingProject {
                        TextField(Localizations.Projects.name, text: $options.projectName)
                            .textFieldStyle(.roundedBorder)
                    } else {
                        ProjectPicker(destination: $options.destination, catalog: model.state.catalog, source: options.source)
                    }
                    Button {
                        options.creatingProject.toggle()
                    } label: {
                        Image(systemName: options.creatingProject ? "xmark.circle" : "folder.badge.plus")
                    }
                    .help(options.creatingProject ? Localizations.Studio.cancel : Localizations.Projects.new)
                }
            }
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(options.editing ? Localizations.Copy.apply : Localizations.Copy.open) {
                    model.applyCopy(options)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(options.creatingProject && options.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .disabled(importing || model.state.busy || options.score.valid(for: options.source) == false)
            }
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(280))
    }

}

struct ModeHelpButton<Content: View>: View {

    @State private var showing = false
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button {
            showing.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
        .popover(isPresented: $showing) {
            VStack(alignment: .leading, spacing: Margin.x6, content: content)
                .frame(width: Margin.x(160), alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Margin.x8)
        }
    }

}

struct ModeExplanation: View {

    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x2) {
            Text(title).font(.headline)
            Text(detail).foregroundStyle(.secondary)
        }
    }

}
