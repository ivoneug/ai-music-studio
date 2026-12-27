// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

@MainActor
extension StudioProvider {

    func exportAlbum(_ id: UUID, to folder: URL) async throws -> URL {
        guard let album = state.catalog.album(id) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let export = try AlbumExport(album: album, catalog: state.catalog, songs: state.songs)
        return try await export.write(in: folder)
    }

    func loadProjects() throws {
        state.projectsReady = false
        var catalog = try library.loadCatalog()
        catalog.reconcile(state.songs)
        state.catalog = catalog
        state.projectsReady = true
    }

    func changeProject(_ change: ProjectChange) -> Bool {
        guard state.busy == false, state.projectsReady else {
            return false
        }
        return saveProjectChange(change)
    }

    func assignPublished(_ song: Song, destination: ProjectDestination) {
        let target: UUID?
        switch destination {
        case .unassigned:
            return
        case .project(let id):
            target = id
        case .inherit:
            target = song.sourceID.flatMap { state.catalog.containing($0)?.id }
        }
        if let target {
            _ = saveProjectChange(.move([song.id], target))
        }
    }

    func forgetProjectMember(_ song: Song) {
        guard state.catalog.containing(song.id) != nil ||
                state.catalog.albums.contains(where: { $0.entries.contains(.version(song.id)) }) else {
            return
        }
        if saveProjectChange(.forget(song.id)) == false {
            state.catalog.reconcile(state.songs)
        }
    }

    private func saveProjectChange(_ change: ProjectChange) -> Bool {
        guard state.projectsReady else {
            return false
        }
        do {
            var next = state.catalog
            try next.apply(change, songs: state.songs)
            try library.saveCatalog(next)
            state.catalog = next
            changes.send()
            return true
        } catch {
            report(error)
            return false
        }
    }

}
