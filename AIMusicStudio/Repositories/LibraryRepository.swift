// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

protocol LibraryRepositoryProtocol {
    func songs() throws -> [Song]
    func save(_ song: Song) throws
}

final class LibraryRepository {

    private func metadata(_ song: Song) -> URL {
        song.audio.deletingLastPathComponent().appending(path: "song.json")
    }

}

// MARK: - LibraryRepositoryProtocol
extension LibraryRepository: LibraryRepositoryProtocol {

    func songs() throws -> [Song] {
        let manager = FileManager.default
        try manager.createDirectory(at: StudioPaths.library, withIntermediateDirectories: true)
        let folders = try manager.contentsOfDirectory(at: StudioPaths.library, includingPropertiesForKeys: nil)
        return folders.compactMap { folder -> Song? in
            guard let data = try? Data(contentsOf: folder.appending(path: "song.json")),
                  let song = try? JSONDecoder().decode(Song.self, from: data),
                  song.id.uuidString == folder.lastPathComponent, manager.fileExists(atPath: song.audio.path) else {
                return nil
            }
            return song
        }.sorted { $0.date > $1.date }
    }

    func save(_ song: Song) throws {
        try JSONEncoder().encode(song).write(to: metadata(song), options: .atomic)
    }

}
