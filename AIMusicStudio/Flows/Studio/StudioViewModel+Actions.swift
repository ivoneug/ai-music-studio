// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct ProjectSheet: Identifiable {
    let id = UUID()
    var name = String.empty
    var tracks = Set<UUID>()
    var editing: UUID?
}

extension StudioViewModel {

    func saveNote(_ text: String, for song: Song) -> Bool {
        provider.saveNote(text, for: song)
    }

    func compare(_ ids: Set<UUID>) -> Bool {
        let ordered = state.songs.filter { ids.contains($0.id) }
        guard ordered.count == 2 else {
            return false
        }
        return provider.compare(ordered[0].id, ordered[1].id)
    }

    func listen(_ id: UUID) {
        provider.listen(id)
    }

    func endComparison() {
        provider.endComparison()
    }

    var canOrganize: Bool {
        state.projectsReady && state.busy == false
    }

    func projectRows(_ project: MusicProject, collapsed: Set<UUID>) -> [VersionRow] {
        let songs = state.songs.filter { project.tracks.contains($0.id) }
        return VersionTree.rows(songs, collapsed: collapsed)
    }

    func newProject(tracks: Set<UUID> = [], name: String = .empty) {
        projectSheet = ProjectSheet(name: name, tracks: tracks)
    }

    func renameProject(_ project: MusicProject) {
        projectSheet = ProjectSheet(name: project.name, editing: project.id)
    }

    func saveProject(_ form: ProjectSheet) {
        if let id = form.editing {
            if changeProject(.rename(id, form.name)) {
                projectSheet = nil
            }
        } else {
            let project = MusicProject(name: form.name, tracks: form.tracks)
            if changeProject(.create(project)) {
                projectSheet = nil
                open(.project(project.id))
            }
        }
    }

    @discardableResult
    func changeProject(_ change: ProjectChange) -> Bool {
        guard provider.changeProject(change) else {
            return false
        }
        syncProjects()
        if case .delete(let id) = change {
            if destination == .project(id) {
                chooseDestination(.unassigned)
            }
            if navigation.value == .project(id) {
                open(.library)
            }
        }
        return true
    }

    func startVersion(_ project: MusicProject) {
        guard canOrganize else {
            return
        }
        if let original = state.songs.first(where: { $0.id == project.original }) {
            beginCopy(original)
            copyOptions?.score = ScoreOptions(preservation: .full, source: original.hasScore(for: .auto) ? .saved : .audio)
        } else {
            newSong()
            chooseDestination(.project(project.id))
        }
    }

    func beginCopy(_ song: Song) {
        guard provider.state.busy == false else {
            return
        }
        copyOptions = CopyOptions(source: song, editing: false, instrumental: song.draft.instrumental, engine: song.draft.engine)
    }

    func editCopy() {
        guard let copiedSong, provider.state.busy == false else {
            return
        }
        copyOptions = CopyOptions(
            source: copiedSong,
            editing: true,
            instrumental: draft.instrumental,
            engine: draft.engine,
            score: score,
            destination: destination
        )
    }

}
