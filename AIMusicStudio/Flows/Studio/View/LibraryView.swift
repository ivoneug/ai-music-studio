// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct LibraryView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    let section: RootCoordinator.NavigationEvent
    @State var selected = Set<UUID>()
    @State var collapsed = Set<UUID>()
    @State var query = LibraryQuery()
    @State var noteSong: Song?
    @State var selecting = false
    @State private var renaming: UUID?
    @State private var editedTitle = String.empty
    @FocusState private var titleFocus: UUID?

    // MARK: - Computed properties
    var project: MusicProject? {
        guard case .project(let id) = section else {
            return nil
        }
        return model.state.catalog.project(id)
    }

    private var rows: [VersionRow] {
        if let project, query.active == false {
            return model.projectRows(project, collapsed: collapsed)
        }
        let owner = project
        let songs = model.state.songs.filter { song in
            if case .project = section {
                return owner?.tracks.contains(song.id) == true
            }
            return section != .favorites || song.favorite
        }
        return query.results(in: songs).map { VersionRow(song: $0, depth: 0, hasChildren: false) }
    }

    // MARK: - Layout
    var body: some View {
        let visible = rows
        VStack(spacing: .zero) {
            searchBar
            projectToolbar(visible)
            Divider()
            List(visible) { row in
                track(row, song: row.song)
                    .contextMenu {
                        trackMenu(row.song)
                    }
            }
            .overlay {
                if visible.isEmpty {
                    emptyState
                }
            }
        }
        .sheet(item: $noteSong) { song in
            VersionNoteView(model: model, song: song)
        }
        .onChange(of: section) { _, _ in
            renaming = nil
            query = LibraryQuery()
            collapsed.removeAll()
            endSelection()
        }
        .onChange(of: model.state.catalog) { _, _ in
            if selecting {
                endSelection()
            }
        }
        .onChange(of: visible.map(\.id)) { _, ids in
            selected.formIntersection(query.active ? Set(ids) : project?.tracks ?? Set(ids))
        }
    }

    private var emptyState: some View {
        Group {
            if query.active {
                ContentUnavailableView {
                    Label(Localizations.Library.nothing, systemImage: "magnifyingglass")
                } actions: {
                    Button(Localizations.Library.clear) {
                        query = LibraryQuery()
                    }
                }
            } else if let project {
                ContentUnavailableView {
                    Label(Localizations.Projects.empty, systemImage: "folder")
                } description: {
                    Text(Localizations.Projects.emptyNote)
                } actions: {
                    Button(Localizations.Projects.add) {
                        model.open(.library)
                    }
                    Button(Localizations.Studio.newSong) {
                        model.startVersion(project)
                    }
                    .disabled(model.canOrganize == false)
                }
            } else {
                let title = section == .favorites ? Localizations.Studio.emptyFavorites : Localizations.Studio.empty
                ContentUnavailableView(title, systemImage: "music.note.list")
            }
        }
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
                if let pair = model.state.comparison, pair.contains(song.id) {
                    Text(pair.first == song.id ? "A" : "B")
                        .foregroundStyle(Color.accentColor)
                        .font(.caption.bold())
                }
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
                Button {
                    noteSong = song
                } label: {
                    Label(Localizations.Library.note, systemImage: song.note == nil ? "note.text.badge.plus" : "note.text")
                        .foregroundStyle(song.note == nil ? Color.secondary : Color.accentColor)
                }
                .help(song.note ?? Localizations.Library.note)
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

    private func track(_ row: VersionRow, song: Song) -> some View {
        HStack(spacing: Margin.x6) {
            if selecting {
                Toggle(Localizations.Projects.select, isOn: Binding(
                    get: { selected.contains(song.id) },
                    set: { enabled in
                        if enabled {
                            selected.insert(song.id)
                        } else {
                            selected.remove(song.id)
                        }
                    }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
            }
            if project != nil, query.active == false {
                disclosure(row)
            }
            Button {
                model.play(song)
            } label: {
                Image(systemName: model.state.current == song && model.state.playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title)
            }
            .help(Localizations.Studio.play)
            VStack(alignment: .leading) {
                libraryTitle(song)
                HStack(spacing: Margin.x3) {
                    if let owner = model.state.catalog.containing(song.id) {
                        projectBadges(owner, song: song)
                    }
                    Text(song.draft.style).foregroundStyle(.secondary)
                }
                HStack(spacing: Margin.x3) {
                    Text(song.draft.engine.title)
                    if song.draft.engine == .yue {
                        Text(song.draft.mode.title)
                    }
                    if let reference = song.reference {
                        Label(reference.mode.title, systemImage: "waveform")
                            .help(Localizations.Reference.title + " · " + reference.time)
                    } else if song.edit != nil {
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
            if selecting == false {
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
        }
        .buttonStyle(.borderless)
        .padding(.vertical, Margin.x4)
    }

}
