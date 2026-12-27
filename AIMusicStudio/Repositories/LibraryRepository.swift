// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

protocol LibraryRepositoryProtocol {
    func loadCatalog() throws -> ProjectCatalog
    func saveCatalog(_ catalog: ProjectCatalog) throws
    func songs() throws -> [Song]
    func codes(for song: Song) async throws -> String
    func save(_ song: Song) throws
    func trash(_ song: Song) throws
}

final class LibraryRepository {

    private let catalogURL: URL
    private let moveToTrash: (URL) throws -> Void

    init(
        catalogURL: URL = StudioPaths.library.appending(path: "projects.json"),
        moveToTrash: @escaping (URL) throws -> Void = { url in
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        }
    ) {
        self.catalogURL = catalogURL
        self.moveToTrash = moveToTrash
    }

    private func metadata(_ song: Song) -> URL {
        song.audio.deletingLastPathComponent().appending(path: "song.json")
    }

}

// MARK: - LibraryRepositoryProtocol
extension LibraryRepository: LibraryRepositoryProtocol {

    func loadCatalog() throws -> ProjectCatalog {
        do {
            return try JSONDecoder().decode(ProjectCatalog.self, from: Data(contentsOf: catalogURL))
        } catch CocoaError.fileReadNoSuchFile {
            return ProjectCatalog()
        }
    }

    func saveCatalog(_ catalog: ProjectCatalog) throws {
        try FileManager.default.createDirectory(at: catalogURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(catalog).write(to: catalogURL, options: .atomic)
    }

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

    func trash(_ song: Song) throws {
        try moveToTrash(song.audio.deletingLastPathComponent())
    }

    func save(_ song: Song) throws {
        try JSONEncoder().encode(song).write(to: metadata(song), options: .atomic)
    }

}

extension LibraryRepositoryProtocol {

    func codes(for song: Song) async throws -> String {
        if song.draft.engine == .yue {
            return try await yueReplay(for: song).semanticTokens
        }
        return try await codes(at: song.replay, seed: song.draft.resolvedSeed)
    }

    func history(for song: Song) throws -> [SectionEdit] {
        let url = song.audio.deletingLastPathComponent().appending(path: "history.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            return song.edit.map { [$0] } ?? []
        }
        let edits = try JSONDecoder().decode([SectionEdit].self, from: Data(contentsOf: url))
        return edits.filter(\.valid)
    }

    func saveHistory(_ edits: [SectionEdit], for song: Song) throws {
        let url = song.audio.deletingLastPathComponent().appending(path: "history.json")
        try JSONEncoder().encode(edits).write(to: url, options: .atomic)
    }

    func codes(at url: URL, seed: UInt32) async throws -> String {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let replay = try decoder.decode(ReplayDTO.self, from: data)
        guard replay.seed == seed, replay.lmSeed == seed,
              replay.audioCodes.isEmpty == false else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return replay.audioCodes
    }

}

private struct ReplayDTO: Decodable {
    let seed: UInt32
    let lmSeed: UInt32
    let audioCodes: String
}

extension LibraryRepositoryProtocol {

    func yueReplay(for song: Song) async throws -> YueReplay {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let replay = try decoder.decode(YueReplay.self, from: Data(contentsOf: song.replay))
        let tokens = replay.semanticTokens.split(separator: ",", omittingEmptySubsequences: false)
        guard replay.seed == song.draft.renderSeed, replay.lmSeed == song.draft.resolvedSeed,
              song.semanticFrames == nil || song.semanticFrames == tokens.count,
              tokens.count <= song.draft.targetDuration * 25,
              song.draft.duration == 0 || tokens.count == song.draft.targetDuration * 25,
              tokens.allSatisfy({ UInt16($0).map { $0 < 32768 } == true }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return replay
    }

}
