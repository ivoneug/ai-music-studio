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
                case .home:
                    CreateView(model: model)
                        .id(model.draftID)
                case .library, .favorites, .project:
                    LibraryView(model: model, section: section)
                case .album(let id):
                    if let album = model.state.catalog.album(id) {
                        AlbumView(model: model, album: album)
                    }
                case .settings:
                    settings
                }
                StudioFooter(model: model)
            }
            .sheet(item: $model.projectSheet) { form in
                ProjectNameView(form: form, model: model)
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
            .alert(Localizations.Projects.delete, isPresented: Binding(
                get: { model.pendingProjectDeletion != nil },
                set: { if $0 == false { model.pendingProjectDeletion = nil } }
            ), presenting: model.pendingProjectDeletion) { project in
                Button(Localizations.Projects.delete, role: .destructive) {
                    model.changeProject(.delete(project.id))
                }
                Button(Localizations.Studio.cancel, role: .cancel) {}
            } message: { project in
                Text(Localizations.Projects.deleteNote(project.name))
            }
            .alert(Localizations.Albums.delete, isPresented: Binding(
                get: { model.pendingAlbumDeletion != nil },
                set: { if $0 == false { model.pendingAlbumDeletion = nil } }
            ), presenting: model.pendingAlbumDeletion) { album in
                Button(Localizations.Albums.delete, role: .destructive) {
                    model.changeProject(.album(.delete(album.id)))
                }
                Button(Localizations.Studio.cancel, role: .cancel) {}
            } message: { album in
                Text(Localizations.Albums.deleteNote(album.name))
            }
            .navigationTitle(navigationTitle)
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

    private var navigationTitle: String {
        if case .project(let id) = section, let project = model.state.catalog.project(id) {
            return project.name
        }
        if case .album(let id) = section, let album = model.state.catalog.album(id) {
            return album.name
        }
        return section.label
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
            ForEach([RootCoordinator.NavigationEvent.home, .library, .favorites, .settings], id: \.self) { item in
                Label(item.label, systemImage: item.symbol)
                    .tag(item)
            }
            Section(Localizations.Albums.title) {
                ForEach(model.state.catalog.albums) { album in
                    Label(album.name, systemImage: "square.stack")
                        .lineLimit(1)
                        .badge(album.entries.count)
                        .tag(RootCoordinator.NavigationEvent.album(album.id))
                        .contextMenu {
                            AlbumMenu(model: model, album: album)
                        }
                }
                Button {
                    model.editAlbum()
                } label: {
                    Label(Localizations.Albums.new, systemImage: "plus.square.on.square")
                }
                .buttonStyle(.plain)
                .disabled(model.canOrganize == false)
            }
            Section(Localizations.Projects.title) {
                ForEach(model.state.catalog.projects) { project in
                    Label(project.name, systemImage: "folder")
                        .lineLimit(1)
                        .badge(project.tracks.count)
                        .tag(RootCoordinator.NavigationEvent.project(project.id))
                        .contextMenu {
                            ProjectMenu(project: project, model: model)
                                .disabled(model.canOrganize == false)
                        }
                }
                Button {
                    model.newProject()
                } label: {
                    Label(Localizations.Projects.new, systemImage: "folder.badge.plus")
                }
                .buttonStyle(.plain)
                .disabled(model.canOrganize == false)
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
        case .album:
            return Localizations.Albums.title
        case .project:
            return Localizations.Projects.title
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
        case .album:
            return "square.stack"
        case .project:
            return "folder"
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
