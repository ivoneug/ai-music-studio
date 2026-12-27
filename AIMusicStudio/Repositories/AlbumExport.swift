// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct AlbumExport {

    private let name: String
    private let files: [(source: URL, name: String)]

    init(album: MusicAlbum, catalog: ProjectCatalog, songs: [Song]) throws {
        let tracks = catalog.tracks(in: album, songs: songs)
        guard AlbumTrack.canExport(tracks) else {
            throw CocoaError(.fileNoSuchFile)
        }
        name = Self.safeName(album.name, fallback: Localizations.Albums.title)
        files = try tracks.map { track in
            guard let song = track.song else {
                throw CocoaError(.fileNoSuchFile)
            }
            let title = Self.safeName(song.title, fallback: track.label)
            return (song.audio, "\(track.label) - \(title).wav")
        }
    }

    func write(in parent: URL) async throws -> URL {
        let manager = FileManager.default
        let staging = parent.appending(path: ".\(UUID().uuidString)", directoryHint: .isDirectory)
        try manager.createDirectory(at: staging, withIntermediateDirectories: false)
        do {
            for file in files {
                try Task.checkCancellation()
                try manager.copyItem(at: file.source, to: staging.appending(path: file.name))
            }
            try Task.checkCancellation()
            var destination = parent.appending(path: name, directoryHint: .isDirectory)
            var suffix = 2
            while manager.fileExists(atPath: destination.path) {
                destination = parent.appending(path: "\(name) (\(suffix))", directoryHint: .isDirectory)
                suffix += 1
            }
            try manager.moveItem(at: staging, to: destination)
            return destination
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
    }

    private static func safeName(_ text: String, fallback: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:").union(.controlCharacters)
        let trimmed = text.components(separatedBy: invalid).joined(separator: "-")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        var value = String.empty
        for character in trimmed {
            guard value.utf8.count + character.utf8.count <= Constants.byteLimit else {
                break
            }
            value.append(character)
        }
        return value.isEmpty ? fallback : value
    }

}

private enum Constants {
    static let byteLimit = 200
}
