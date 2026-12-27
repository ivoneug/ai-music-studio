// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct AlbumMenu: View {

    @ObservedObject var model: StudioViewModel
    let album: MusicAlbum

    var body: some View {
        Group {
            Button(Localizations.Albums.rename) {
                model.editAlbum(album)
            }
            Button(Localizations.Albums.delete, role: .destructive) {
                model.pendingAlbumDeletion = album
            }
        }
        .disabled(model.canOrganize == false)
    }

}

struct AlbumView: View {

    // MARK: - Properties
    @ObservedObject var model: StudioViewModel
    let album: MusicAlbum

    // MARK: - Computed properties
    private var available: [MusicProject] {
        model.state.catalog.projects.filter { album.entries.contains(.master($0.id)) == false }
    }

    // MARK: - Layout
    var body: some View {
        let tracks = model.state.catalog.tracks(in: album, songs: model.state.songs)
        let ready = AlbumTrack.canExport(tracks)
        VStack(spacing: .zero) {
            HStack(spacing: Margin.x5) {
                Menu(Localizations.Albums.add) {
                    ForEach(available) { project in
                        Button(project.name) {
                            model.order(album, entries: album.entries + [.master(project.id)])
                        }
                    }
                }
                .fixedSize()
                .disabled(available.isEmpty || model.canOrganize == false)
                versionMenu
                Menu {
                    AlbumMenu(model: model, album: album)
                } label: {
                    Label(Localizations.Projects.manage, systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                }
                .fixedSize()
                Spacer()
                if let task = model.albumExport {
                    ProgressView().controlSize(.small)
                    Button(Localizations.Studio.cancel) {
                        task.cancel()
                    }
                } else {
                    Button {
                        model.exportAlbum(album)
                    } label: {
                        Label(Localizations.Albums.export, systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(ready == false)
                }
            }
            .padding(Margin.x8)
            Divider()
            if tracks.isEmpty {
                ContentUnavailableView {
                    Label(Localizations.Albums.empty, systemImage: "square.stack")
                } description: {
                    Text(Localizations.Albums.hint)
                } actions: {
                    if model.state.catalog.projects.isEmpty {
                        Button(Localizations.Projects.new) {
                            model.newProject()
                        }
                        .disabled(model.canOrganize == false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(tracks) { track in
                        row(track)
                    }
                    .onMove { offsets, target in
                        var ids = album.entries
                        ids.move(fromOffsets: offsets, toOffset: target)
                        model.order(album, entries: ids)
                    }
                }
                if ready == false {
                    let missing = tracks.contains { $0.song == nil }
                    Label(missing ? Localizations.Albums.missing : Localizations.Albums.duplicate, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.secondary)
                        .padding(Margin.x6)
                }
            }
        }
    }

    private var versionMenu: some View {
        let catalog = model.state.catalog
        let included = Set(album.entries.compactMap { $0.songID(in: catalog) })
        let songs = model.state.songs.filter { included.contains($0.id) == false }
        let groups = Dictionary(grouping: songs) { catalog.containing($0.id)?.id }
        return Menu(Localizations.Albums.addVersion) {
            ForEach(catalog.projects) { project in
                if let versions = groups[project.id] {
                    Menu(project.name) {
                        versionButtons(versions)
                    }
                }
            }
            if let versions = groups[nil] {
                Menu(Localizations.Projects.none) {
                    versionButtons(versions)
                }
            }
        }
        .fixedSize()
        .disabled(songs.isEmpty || model.canOrganize == false)
    }

    private func versionButtons(_ songs: [Song]) -> some View {
        ForEach(songs) { song in
            Button("\(song.title) · \(song.draft.seedLabel) · \(song.date.formatted())") {
                model.order(album, entries: album.entries + [.version(song.id)])
            }
        }
    }

    private func row(_ track: AlbumTrack) -> some View {
        HStack(spacing: Margin.x6) {
            Text(track.label).monospacedDigit().foregroundStyle(.secondary)
            Button {
                if let song = track.song {
                    model.play(song)
                }
            } label: {
                let playing = model.state.playing && model.state.current?.id == track.song?.id
                Image(systemName: playing ? "pause.circle.fill" : "play.circle.fill").font(.title)
            }
            .disabled(track.song == nil)
            .help(Localizations.Studio.play)
            VStack(alignment: .leading, spacing: Margin.x2) {
                switch track.id {
                case .master(let id):
                    if let project = model.state.catalog.project(id) {
                        Button {
                            model.open(.project(id))
                        } label: {
                            Label(project.name, systemImage: "folder").font(.headline)
                        }
                        masterMenu(track, project: project)
                    }
                case .version(let id):
                    if let song = track.song {
                        Text(song.title).font(.headline)
                        HStack {
                            Label(Localizations.Albums.fixed, systemImage: "pin.fill")
                            Text(song.draft.seedLabel)
                            if let project = model.state.catalog.containing(id) {
                                Button(project.name) {
                                    model.open(.project(project.id))
                                }
                            }
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .lineLimit(1)
            Spacer()
            if let song = track.song {
                Text(String(format: "%d:%02d", song.length / 60, song.length % 60))
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            HStack(spacing: Margin.x5) {
                moveButton(track, up: true)
                moveButton(track, up: false)
                Button {
                    model.order(album, entries: album.entries.filter { $0 != track.id })
                } label: {
                    Label(Localizations.Albums.remove, systemImage: "minus.circle")
                }
                .help(Localizations.Albums.remove)
            }
            .labelStyle(.iconOnly)
            .disabled(model.canOrganize == false)
        }
        .buttonStyle(.borderless)
        .padding(.vertical, Margin.x5)
        .moveDisabled(model.canOrganize == false)
    }

    @ViewBuilder
    private func masterMenu(_ track: AlbumTrack, project: MusicProject) -> some View {
        if project.tracks.isEmpty {
            Button(Localizations.Albums.open) {
                model.open(.project(project.id))
            }
        } else {
            Menu {
                ForEach(model.state.songs.filter { project.tracks.contains($0.id) }) { song in
                    Button {
                        model.changeProject(.master(project.id, song.id))
                    } label: {
                        let title = "\(song.title) · \(song.draft.seedLabel) · \(song.date.formatted())"
                        if song.id == track.song?.id {
                            Label(title, systemImage: "checkmark")
                        } else {
                            Text(title)
                        }
                    }
                }
            } label: {
                if let song = track.song {
                    Label(song.title, systemImage: "star.fill").foregroundStyle(.secondary)
                } else {
                    Label(Localizations.Albums.choose, systemImage: "star")
                }
            }
            .menuStyle(.borderlessButton)
            .disabled(model.canOrganize == false)
            .help(Localizations.Albums.choose)
        }
    }

    private func moveButton(_ track: AlbumTrack, up: Bool) -> some View {
        let index = track.number - 1
        let target = index + (up ? -1 : 1)
        let title = up ? Localizations.Albums.up : Localizations.Albums.down
        return Button {
            var ids = album.entries
            ids.swapAt(index, target)
            model.order(album, entries: ids)
        } label: {
            Label(title, systemImage: up ? "arrow.up" : "arrow.down")
        }
        .help(title)
        .disabled(album.entries.indices.contains(target) == false)
    }

}
