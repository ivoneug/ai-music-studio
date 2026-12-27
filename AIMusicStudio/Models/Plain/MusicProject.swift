// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct MusicProject: Codable, Identifiable, Equatable {

    var id = UUID()
    var name: String
    var tracks = Set<UUID>()
    var original: UUID?
    var master: UUID?

    mutating func remove(_ ids: Set<UUID>) {
        tracks.subtract(ids)
        if let original, ids.contains(original) {
            self.original = nil
        }
        if let master, ids.contains(master) {
            self.master = nil
        }
    }

}

enum ProjectDestination: Hashable {
    case inherit
    case unassigned
    case project(UUID)
}

enum ProjectChange {
    case album(AlbumChange)
    case forget(UUID)
    case create(MusicProject)
    case rename(UUID, String)
    case delete(UUID)
    case move(Set<UUID>, UUID?)
    case original(UUID, UUID?)
    case master(UUID, UUID?)
}

struct ProjectCatalog: Codable, Equatable {

    private(set) var projects: [MusicProject] = []

    private(set) var albums: [MusicAlbum] = []

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        projects = try values.decode([MusicProject].self, forKey: .projects)
        albums = try values.decodeIfPresent([MusicAlbum].self, forKey: .albums) ?? []
    }

    func project(_ id: UUID) -> MusicProject? {
        projects.first { $0.id == id }
    }

    func containing(_ song: UUID) -> MusicProject? {
        projects.first { $0.tracks.contains(song) }
    }

    mutating func reconcile(_ songs: [Song]) {
        let available = Set(songs.map(\.id))
        for index in albums.indices {
            albums[index].entries.removeAll { entry in
                if case .version(let id) = entry {
                    return available.contains(id) == false
                }
                return false
            }
        }
        for index in projects.indices {
            projects[index].remove(projects[index].tracks.subtracting(available))
        }
    }

    mutating func apply(_ change: ProjectChange, songs: [Song]) throws {
        switch change {
        case .album(let update):
            try applyAlbum(update, songs: songs)
        case .forget(let id):
            try apply(.move([id], nil), songs: songs)
            for index in albums.indices {
                albums[index].entries.removeAll { $0 == .version(id) }
            }
        case .create(var project):
            guard self.project(project.id) == nil else {
                throw CocoaError(.fileWriteFileExists)
            }
            project.name = try checked(project.name)
            let ids = project.tracks
            project.tracks = []
            project.original = nil
            project.master = nil
            projects.append(project)
            try apply(.move(ids, project.id), songs: songs)
        case .rename(let id, let name):
            let index = try position(id)
            projects[index].name = try checked(name)
        case .delete(let id):
            let index = try position(id)
            projects.remove(at: index)
            for album in albums.indices {
                albums[album].entries.removeAll { $0 == .master(id) }
            }
        case .move(let ids, let destination):
            let target = try destination.map(position)
            guard target == nil || ids.isSubset(of: Set(songs.map(\.id))) else {
                throw CocoaError(.fileNoSuchFile)
            }
            for index in projects.indices where index != target {
                projects[index].remove(ids)
            }
            if let target {
                let empty = projects[target].tracks.isEmpty
                projects[target].tracks.formUnion(ids)
                if empty {
                    let roots = songs.filter { ids.contains($0.id) && $0.sourceID.map(ids.contains) != true }
                    if roots.count == 1 {
                        projects[target].original = roots.first?.id
                    }
                }
            }
        case .original(let id, let track), .master(let id, let track):
            let index = try position(id)
            guard track.map(projects[index].tracks.contains) != false else {
                throw CocoaError(.fileNoSuchFile)
            }
            if case .original = change {
                projects[index].original = track
            } else {
                projects[index].master = track
            }
        }
    }

    private mutating func applyAlbum(_ change: AlbumChange, songs: [Song]) throws {
        switch change {
        case .create(var album):
            guard self.album(album.id) == nil else {
                throw CocoaError(.fileWriteFileExists)
            }
            try validate(album.entries, songs: songs)
            album.name = try checked(album.name)
            albums.append(album)
        case .rename(let id, let name):
            let index = try albumPosition(id)
            albums[index].name = try checked(name)
        case .delete(let id):
            let index = try albumPosition(id)
            albums.remove(at: index)
        case .order(let id, let ids):
            let index = try albumPosition(id)
            try validate(ids, songs: songs)
            albums[index].entries = ids
        }
    }

    private func validate(_ entries: [AlbumEntry], songs: [Song]) throws {
        let allowed = Set(projects.map { AlbumEntry.master($0.id) } + songs.map { AlbumEntry.version($0.id) })
        let unique = Set(entries)
        guard unique.count == entries.count, unique.isSubset(of: allowed) else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
    }

    private func albumPosition(_ id: UUID) throws -> Int {
        guard let index = albums.firstIndex(where: { $0.id == id }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return index
    }

    private func checked(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        return trimmed
    }

    private func position(_ id: UUID) throws -> Int {
        guard let index = projects.firstIndex(where: { $0.id == id }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return index
    }

}

struct VersionRow: Identifiable {
    let song: Song
    let depth: Int
    let hasChildren: Bool

    var id: UUID { song.id }
}

enum VersionTree {

    static func rows(_ songs: [Song], collapsed: Set<UUID> = []) -> [VersionRow] {
        let ids = Set(songs.map(\.id))
        let children = Dictionary(grouping: songs, by: \.sourceID)
        let roots = songs.filter { $0.sourceID.map(ids.contains) != true }
        var seen = Set<UUID>()
        var result: [VersionRow] = []
        // Traverse hidden descendants too, so the cycle fallback cannot show them as roots.
        for root in roots + songs where seen.contains(root.id) == false {
            var stack = [(root, 0, false)]
            while let (song, depth, hidden) = stack.popLast() {
                guard seen.insert(song.id).inserted else {
                    continue
                }
                let branch = children[song.id] ?? []
                if hidden == false {
                    result.append(VersionRow(song: song, depth: depth, hasChildren: branch.isEmpty == false))
                }
                for child in branch.reversed() {
                    stack.append((child, depth + 1, hidden || collapsed.contains(song.id)))
                }
            }
        }
        return result
    }

    static func suggestions(_ songs: [Song], catalog: ProjectCatalog) -> [MusicProject] {
        let available = songs.filter { catalog.containing($0.id) == nil }
        var groups: [MusicProject] = []
        for row in rows(available) {
            if row.depth == 0 {
                groups.append(MusicProject(id: row.id, name: row.song.title))
            }
            groups[groups.count - 1].tracks.insert(row.id)
        }
        return groups.filter { $0.tracks.count > 1 }
    }

}
