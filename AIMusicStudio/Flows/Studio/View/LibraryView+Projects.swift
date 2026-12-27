// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

extension LibraryView {

    func projectToolbar(_ rows: [VersionRow]) -> some View {
        HStack(spacing: Margin.x5) {
            if selecting {
                Text(Localizations.Projects.selected(selected.count)).monospacedDigit()
                Button(Localizations.Projects.selectAll) {
                    let visible = Set(rows.map(\.id))
                    selected = query.active ? visible : project?.tracks ?? visible
                }
                Spacer()
                ProjectMoveMenu(model: model, ids: selected, done: endSelection)
                    .fixedSize()
                Button(Localizations.Studio.cancel, action: endSelection)
            } else {
                if let project {
                    Menu {
                        rolePicker(project, original: true)
                        rolePicker(project, original: false)
                        Divider()
                        ProjectMenu(project: project, model: model)
                    } label: {
                        Label(Localizations.Projects.manage, systemImage: "slider.horizontal.3")
                    }
                    .fixedSize()
                    .disabled(model.canOrganize == false)
                    if let master = model.state.songs.first(where: { $0.id == project.master }) {
                        Button {
                            model.play(master)
                        } label: {
                            Label(Localizations.Projects.master, systemImage: "play.fill")
                                .labelStyle(.titleAndIcon)
                        }
                        .help(master.title)
                    }
                    if project.tracks.isEmpty == false {
                        Button {
                            model.startVersion(project)
                        } label: {
                            let title = project.original == nil ? Localizations.Studio.newSong : Localizations.Projects.version
                            Label(title, systemImage: "plus")
                        }
                        .disabled(model.canOrganize == false)
                    }
                } else if section == .library, query.active == false {
                    let groups = VersionTree.suggestions(model.state.songs, catalog: model.state.catalog)
                    if groups.isEmpty == false {
                        Menu {
                            ForEach(groups) { group in
                                Button(Localizations.Projects.group(group.name, group.tracks.count)) {
                                    selected = group.tracks
                                    selecting = true
                                }
                            }
                        } label: {
                            Label(Localizations.Projects.suggest, systemImage: "arrow.triangle.branch")
                        }
                        .fixedSize()
                        .disabled(model.canOrganize == false)
                    }
                }
                Spacer()
                Button {
                    selecting = true
                } label: {
                    Label(Localizations.Projects.select, systemImage: "checkmark.circle")
                }
                .disabled(rows.isEmpty || model.canOrganize == false)
            }
        }
        .padding(.horizontal, Margin.x8)
        .padding(.vertical, Margin.x5)
    }

    func endSelection() {
        selecting = false
        selected.removeAll()
    }

    func disclosure(_ row: VersionRow) -> some View {
        Group {
            if row.hasChildren {
                Button {
                    if collapsed.remove(row.id) == nil {
                        collapsed.insert(row.id)
                    }
                } label: {
                    Image(systemName: collapsed.contains(row.id) ? "chevron.right" : "chevron.down")
                        .font(.caption.bold())
                        .frame(width: Margin.x8, height: Margin.x12)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Localizations.Projects.branch)
            } else if row.depth > 0 {
                Image(systemName: "arrow.turn.down.right").foregroundStyle(.secondary)
            } else {
                Color.clear
            }
        }
        .frame(width: Margin.x8, height: Margin.x12)
        .padding(.leading, Margin.x(CGFloat(min(row.depth, 4) * 7)))
    }

    @ViewBuilder
    func projectBadges(_ owner: MusicProject, song: Song) -> some View {
        Group {
            if song.id == owner.original {
                Label(Localizations.Projects.original, systemImage: "diamond.fill")
            }
            if song.id == owner.master {
                Label(Localizations.Projects.master, systemImage: "star.fill")
            }
            if project == nil {
                Button {
                    model.open(.project(owner.id))
                } label: {
                    Label(owner.name, systemImage: "folder").lineLimit(1)
                }
                .frame(maxWidth: Margin.x(75), alignment: .leading)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Color.accentColor)
        .labelStyle(.titleAndIcon)
    }

    @ViewBuilder
    func trackMenu(_ song: Song) -> some View {
        Menu(Localizations.Albums.addTo) {
            Button(Localizations.Albums.new) {
                model.editAlbum(adding: .version(song.id))
            }
            ForEach(model.state.catalog.albums) { album in
                Button(album.name) {
                    model.order(album, entries: album.entries + [.version(song.id)])
                }
                .disabled(album.containsVersion(song.id, in: model.state.catalog))
            }
        }
        .disabled(model.canOrganize == false)
        Button(Localizations.Library.note) {
            noteSong = song
        }
        if let owner = model.state.catalog.containing(song.id) {
            Button(owner.original == song.id ? Localizations.Projects.clearOriginal : Localizations.Projects.setOriginal) {
                model.changeProject(.original(owner.id, owner.original == song.id ? nil : song.id))
            }
            .disabled(model.canOrganize == false)
            Button(owner.master == song.id ? Localizations.Projects.clearMaster : Localizations.Projects.setMaster) {
                model.changeProject(.master(owner.id, owner.master == song.id ? nil : song.id))
            }
            .disabled(model.canOrganize == false)
        }
        ProjectMoveMenu(model: model, ids: selected.contains(song.id) ? selected : [song.id], done: endSelection)
    }

    private func rolePicker(_ project: MusicProject, original: Bool) -> some View {
        let selection = Binding<UUID?>(
            get: { original ? project.original : project.master },
            set: { id in
                model.changeProject(original ? .original(project.id, id) : .master(project.id, id))
            }
        )
        return Picker(original ? Localizations.Projects.original : Localizations.Projects.master, selection: selection) {
            Text(Localizations.Projects.unset).tag(UUID?.none)
            ForEach(model.state.songs.filter { project.tracks.contains($0.id) }) { song in
                Text("\(song.title) · \(song.draft.seedLabel) · \(song.date.formatted())").tag(Optional(song.id))
            }
        }
    }

}
