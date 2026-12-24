// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct StudioView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    let section: RootCoordinator.NavigationEvent

    // MARK: - Layout
    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 168, ideal: 206, max: 280)
        } detail: {
            VStack(spacing: .zero) {
                switch section {
                case .create:
                    CreateView(model: model)
                case .library:
                    library(model.state.songs, empty: Localizations.Studio.empty)
                case .favorites:
                    library(model.state.songs.filter(\.favorite), empty: Localizations.Studio.emptyFavorites)
                case .settings:
                    settings
                }
                StudioFooter(model: model)
            }
            .navigationTitle(section.label)
            .toolbar {
                if #available(macOS 26.0, *) {
                    ToolbarItem(placement: .automatic) {
                        modelLabel
                    }
                    .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .automatic) {
                        modelLabel
                    }
                }
            }
        }
    }

    private var modelLabel: some View {
        Label("MiniMax Music 3", systemImage: "cpu")
            .labelStyle(.titleAndIcon)
            .foregroundStyle(.secondary)
            .fixedSize()
            .padding(.trailing, Margin.x8)
            .help(Localizations.Studio.local)
    }

    private var sidebar: some View {
        List(selection: Binding(get: { section }, set: model.open)) {
            ForEach(RootCoordinator.NavigationEvent.allCases, id: \.self) { item in
                Label(item.label, systemImage: item.symbol)
                    .tag(item)
            }
            if model.state.songs.isEmpty == false {
                Section(Localizations.Studio.recent) {
                    ForEach(model.state.songs.prefix(6)) { song in
                        Button {
                            model.play(song)
                        } label: {
                            Label(song.title, systemImage: model.state.current == song ? "waveform" : "music.note")
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var settings: some View {
        Form {
            Section("MiniMax Music 3 · Q5_K_M") {
                Text(Localizations.Studio.settingsNote)
                if model.state.ready {
                    Label(Localizations.Studio.ready, systemImage: "checkmark.circle")
                } else {
                    Button(Localizations.Studio.install, action: model.install)
                        .disabled(model.state.busy)
                }
                if let url = URL(string: "https://huggingface.co/MiniMaxAI/MiniMax-Music3/blob/main/LICENSE") {
                    Link(Localizations.Studio.license, destination: url)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func library(_ songs: [Song], empty: String) -> some View {
        List(songs) { song in
            HStack(spacing: Margin.x6) {
                Button {
                    model.play(song)
                } label: {
                    Image(systemName: model.state.current == song && model.state.playing ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title)
                }
                .help(Localizations.Studio.play)
                VStack(alignment: .leading) {
                    Text(song.title).font(.headline)
                    Text(song.draft.style).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer()
                Text(song.date, style: .date).foregroundStyle(.secondary)
                Button {
                    model.favorite(song)
                } label: {
                    Image(systemName: song.favorite ? "heart.fill" : "heart")
                }
                .help(Localizations.Studio.like)
                Button {
                    model.reuse(song)
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .help(Localizations.Studio.reuse)
                Button {
                    model.export(song)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .help(Localizations.Studio.export)
            }
            .buttonStyle(.borderless)
            .padding(.vertical, Margin.x4)
        }
        .overlay {
            if songs.isEmpty {
                ContentUnavailableView(empty, systemImage: "music.note.list")
            }
        }
    }

}

private extension RootCoordinator.NavigationEvent {

    var label: String {
        switch self {
        case .create:
            return Localizations.Studio.create
        case .library:
            return Localizations.Studio.library
        case .favorites:
            return Localizations.Studio.favorites
        case .settings:
            return Localizations.Studio.settings
        }
    }

    var symbol: String {
        switch self {
        case .create:
            return "plus.circle"
        case .library:
            return "music.note.list"
        case .favorites:
            return "heart"
        case .settings:
            return "gearshape"
        }
    }

}
