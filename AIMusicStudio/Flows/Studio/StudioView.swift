// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct StudioView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    let section: RootCoordinator.NavigationEvent
    @State private var renaming: UUID?
    @State private var editedTitle = String.empty
    @FocusState private var titleFocus: UUID?

    // MARK: - Layout
    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 168, ideal: 206, max: 280)
        } detail: {
            VStack(spacing: .zero) {
                switch section {
                case .home:
                    CreateView(model: model)
                        .id(model.draftID)
                case .library:
                    library(model.state.songs, empty: Localizations.Studio.empty)
                case .favorites:
                    library(model.state.songs.filter(\.favorite), empty: Localizations.Studio.emptyFavorites)
                case .settings:
                    settings
                }
                StudioFooter(model: model)
            }
            .sheet(item: $model.copyOptions) { options in
                CopySongView(options: options, model: model)
            }
            .sheet(item: $model.revision) { selection in
                if selection.kind == .cover {
                    CoverView(selection: selection, model: model)
                } else {
                    RevisionView(selection: selection, submit: model.revise)
                }
            }
            .sheet(item: $model.editSource) { source in
                ReinterpretView(model: model, source: source)
                    .interactiveDismissDisabled()
            }
            .alert(item: $model.pendingDeletion) { song in
                Alert(
                    title: Text(Localizations.Studio.trashTitle(song.title)),
                    message: Text(Localizations.Studio.trashMessage),
                    primaryButton: .destructive(Text(Localizations.Studio.trash)) {
                        model.trash(song)
                    },
                    secondaryButton: .cancel(Text(Localizations.Studio.cancel))
                )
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
        Menu {
            Picker(Localizations.Studio.model, selection: Binding(get: { model.draft.engine }, set: model.select)) {
                ForEach(MusicModel.allCases, id: \.self) { engine in
                    Text(engine.title).tag(engine)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(model.draft.engine.title, systemImage: "cpu")
                .labelStyle(.titleAndIcon)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .padding(.trailing, Margin.x8)
        .help(Localizations.Studio.model)
        .disabled(model.state.busy)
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
        .safeAreaInset(edge: .top) {
            Button(action: model.newSong) {
                Label(Localizations.Studio.newSong, systemImage: "plus")
                    .labelStyle(.titleAndIcon)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut("n", modifiers: .command)
            .disabled(model.state.busy)
            .padding(.horizontal, Margin.x6)
            .padding(.vertical, Margin.x4)
        }
    }

    private var settings: some View {
        Form {
            Section(model.draft.engine.details) {
                Text(Localizations.Studio.settingsNote)
                if model.state.ready {
                    Label(Localizations.Studio.ready, systemImage: "checkmark.circle")
                } else {
                    Button(model.draft.engine.installTitle, action: model.install)
                        .disabled(model.state.busy)
                }
                if let url = model.draft.engine.modelURL {
                    Link(model.draft.engine == .yue ? Localizations.Studio.modelCard : Localizations.Studio.license, destination: url)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func revisionButtons(_ song: Song) -> some View {
        HStack(spacing: Margin.x4) {
            Button(Localizations.Cover.title) {
                model.revision = Revision(source: song, kind: .cover)
            }
            .help(Localizations.Cover.hint)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Margin.x4) {
                    engineActions(song)
                }
                Menu {
                    engineActions(song)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel(Localizations.Cover.more)
            }
            .disabled(model.state.installed.contains(song.draft.engine) == false)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .disabled(model.state.busy)
    }

    @ViewBuilder
    private func engineActions(_ song: Song) -> some View {
        if song.draft.engine == .miniMax {
            Button(Localizations.Edit.title) {
                model.editSource = song
            }
        } else {
            Button(Localizations.Studio.rerender) {
                model.revision = Revision(source: song, kind: .rerender)
            }
            .help(Localizations.Studio.rerenderNote)
        }
        Button(song.draft.extendTitle) {
            model.revision = Revision(source: song, kind: .extend)
        }
        .disabled(song.edit != nil || song.length >= Draft.durations.upperBound)
        Button(Localizations.Studio.remaster) {
            model.revision = Revision(source: song, kind: .remaster)
        }
        .disabled(song.draft.steps >= 60)
    }

    private func libraryTitle(_ song: Song) -> some View {
        HStack(spacing: Margin.x3) {
            if renaming == song.id {
                TextField(Localizations.Studio.rename, text: $editedTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocus, equals: song.id)
                    .onAppear {
                        titleFocus = song.id
                    }
                    .onSubmit {
                        saveTitle(song)
                    }
                    .onExitCommand {
                        renaming = nil
                    }
                Button {
                    saveTitle(song)
                } label: {
                    Label(Localizations.Studio.saveTitle, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
                .help(Localizations.Studio.saveTitle)
                .disabled(editedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button {
                    renaming = nil
                } label: {
                    Label(Localizations.Studio.cancel, systemImage: "xmark.circle")
                }
                .help(Localizations.Studio.cancel)
            } else {
                Text(song.title)
                    .font(.headline)
                    .onTapGesture(count: 2) {
                        beginRename(song)
                    }
                Button {
                    beginRename(song)
                } label: {
                    Label(Localizations.Studio.rename, systemImage: "pencil")
                        .foregroundStyle(.secondary)
                }
                .help(Localizations.Studio.rename)
                Text(song.date, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .layoutPriority(-1)
            }
        }
        .labelStyle(.iconOnly)
    }

    private func beginRename(_ song: Song) {
        editedTitle = song.title
        renaming = song.id
    }

    private func saveTitle(_ song: Song) {
        if model.rename(song, to: editedTitle) {
            renaming = nil
        } else {
            titleFocus = song.id
        }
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
                    libraryTitle(song)
                    Text(song.draft.style).foregroundStyle(.secondary)
                    HStack(spacing: Margin.x3) {
                        Text(song.draft.engine.title)
                        if song.draft.engine == .yue {
                            Text(song.draft.mode.title)
                        }
                        if song.edit != nil {
                            Text(Localizations.Edit.badge)
                        } else if let operation = song.operation {
                            Text(operation.title(for: song.draft))
                        }
                        Text(String(format: "%d:%02d", song.length / 60, song.length % 60))
                        Text(song.draft.qualityTitle)
                        Text(song.draft.seedLabel)
                            .textSelection(.enabled)
                            .help(song.draft.seedLabel)
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(minWidth: Margin.x(80), alignment: .leading)
                Spacer()
                revisionButtons(song)
                    .layoutPriority(1)
                Button {
                    model.favorite(song)
                } label: {
                    Image(systemName: song.favorite ? "heart.fill" : "heart")
                }
                .help(Localizations.Studio.like)
                Button {
                    model.beginCopy(song)
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(model.state.busy)
                .help(Localizations.Studio.reuse)
                Button {
                    model.export(song)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .help(Localizations.Studio.export)
                TrashSongButton(model: model, song: song)
            }
            .buttonStyle(.borderless)
            .padding(.vertical, Margin.x4)
        }
        .onChange(of: section) { _, _ in
            renaming = nil
        }
        .overlay {
            if songs.isEmpty {
                ContentUnavailableView(empty, systemImage: "music.note.list")
            }
        }
    }

}

struct TrashSongButton: View {
    @ObservedObject var model: StudioViewModel
    let song: Song

    var body: some View {
        Button {
            model.pendingDeletion = song
        } label: {
            Label(Localizations.Studio.trash, systemImage: "trash")
                .labelStyle(.iconOnly)
        }
        .disabled(model.state.busy)
        .help(Localizations.Studio.trash)
    }
}

private extension RootCoordinator.NavigationEvent {

    var label: String {
        switch self {
        case .home:
            return Localizations.Studio.home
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
        case .home:
            return "house"
        case .library:
            return "music.note.list"
        case .favorites:
            return "heart"
        case .settings:
            return "gearshape"
        }
    }

}
