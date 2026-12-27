// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum AlbumEntry: Codable, Hashable {
    case master(UUID)
    case version(UUID)

    func songID(in catalog: ProjectCatalog) -> UUID? {
        switch self {
        case .master(let id):
            return catalog.project(id)?.master
        case .version(let id):
            return id
        }
    }
}

struct MusicAlbum: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var entries: [AlbumEntry] = []

    func containsVersion(_ id: UUID, in catalog: ProjectCatalog) -> Bool {
        entries.contains { $0.songID(in: catalog) == id }
    }
}

extension MusicAlbum {

    private enum LegacyKeys: CodingKey {
        case projects
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        if values.contains(.entries) {
            entries = try values.decode([AlbumEntry].self, forKey: .entries)
        } else {
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            entries = try legacy.decode([UUID].self, forKey: .projects).map(AlbumEntry.master)
        }
    }

}

enum AlbumChange {
    case create(MusicAlbum)
    case rename(UUID, String)
    case delete(UUID)
    case order(UUID, [AlbumEntry])
}

struct AlbumTrack: Identifiable {
    let id: AlbumEntry
    let number: Int
    let song: Song?

    var label: String { String(format: "%02d", number) }

    static func canExport(_ tracks: [AlbumTrack]) -> Bool {
        tracks.isEmpty == false && Set(tracks.compactMap { $0.song?.id }).count == tracks.count
    }
}

extension ProjectCatalog {

    func album(_ id: UUID) -> MusicAlbum? {
        albums.first { $0.id == id }
    }

    func tracks(in album: MusicAlbum, songs: [Song]) -> [AlbumTrack] {
        album.entries.enumerated().map { offset, entry in
            let id = entry.songID(in: self)
            return AlbumTrack(id: entry, number: offset + 1, song: songs.first { $0.id == id })
        }
    }

}
