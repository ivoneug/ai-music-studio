// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import XCTest

final class AlbumTests: XCTestCase {

    func testLegacyCatalogAndOrderedAlbumMembership() throws {
        let first = MusicProject(name: "First")
        let second = MusicProject(name: "Second")
        let legacy = try JSONEncoder().encode(["projects": [first, second]])
        var catalog = try JSONDecoder().decode(ProjectCatalog.self, from: legacy)
        XCTAssertTrue(catalog.albums.isEmpty)
        let album = MusicAlbum(name: "  Record  ", entries: [.master(first.id)])
        let companion = MusicAlbum(name: "Collection", entries: [.master(first.id)])
        try catalog.apply(.album(.create(album)), songs: [])
        try catalog.apply(.album(.create(companion)), songs: [])
        XCTAssertEqual(catalog.album(album.id)?.name, "Record")
        XCTAssertThrowsError(try catalog.apply(.album(.order(album.id, [.master(first.id), .master(first.id)])), songs: []))
        XCTAssertThrowsError(try catalog.apply(.album(.order(album.id, [.master(UUID())])), songs: []))
        try catalog.apply(.album(.order(album.id, [.master(second.id), .master(first.id)])), songs: [])
        try catalog.apply(.album(.rename(album.id, "New title")), songs: [])
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let repo = LibraryRepository(catalogURL: folder.appending(path: "projects.json"))
        try repo.saveCatalog(catalog)
        var reopened = try repo.loadCatalog()
        XCTAssertEqual(reopened.album(album.id)?.entries, [.master(second.id), .master(first.id)])
        XCTAssertEqual(reopened.album(album.id)?.name, "New title")
        try reopened.apply(.delete(first.id), songs: [])
        XCTAssertEqual(reopened.album(album.id)?.entries, [.master(second.id)])
        XCTAssertEqual(reopened.album(companion.id)?.entries, [])
        try reopened.apply(.album(.delete(album.id)), songs: [])
        XCTAssertEqual(reopened.projects, [second])
        XCTAssertNil(reopened.album(album.id))
    }

    func testPinnedVersionSurvivesMasterChangesAndProjectRemoval() throws {
        let songs = ["Country", "Lounge", "Remaster"].map { Song(id: UUID(), date: Date(), title: $0, draft: Draft()) }
        let project = MusicProject(name: "Single", tracks: Set(songs.map(\.id)))
        let old = """
        {"id":"\(UUID())","name":"Record","projects":["\(project.id)"]}
        """
        let album = try JSONDecoder().decode(MusicAlbum.self, from: Data(old.utf8))
        XCTAssertEqual(album.entries, [.master(project.id)])
        var catalog = ProjectCatalog()
        try catalog.apply(.create(project), songs: songs)
        try catalog.apply(.master(project.id, songs[0].id), songs: songs)
        try catalog.apply(.album(.create(album)), songs: songs)
        let version = AlbumEntry.version(songs[1].id)
        try catalog.apply(.album(.order(album.id, [version, .master(project.id)])), songs: songs)
        catalog = try JSONDecoder().decode(ProjectCatalog.self, from: JSONEncoder().encode(catalog))
        let saved = try XCTUnwrap(catalog.album(album.id))
        XCTAssertEqual(catalog.tracks(in: saved, songs: songs).compactMap(\.song), [songs[1], songs[0]])
        try catalog.apply(.master(project.id, songs[2].id), songs: songs)
        XCTAssertEqual(catalog.tracks(in: saved, songs: songs).compactMap(\.song), [songs[1], songs[2]])
        try catalog.apply(.master(project.id, songs[1].id), songs: songs)
        XCTAssertThrowsError(try AlbumExport(album: saved, catalog: catalog, songs: songs))
        try catalog.apply(.delete(project.id), songs: songs)
        XCTAssertEqual(catalog.album(album.id)?.entries, [version])
        try catalog.apply(.forget(songs[1].id), songs: [songs[0], songs[2]])
        XCTAssertEqual(catalog.album(album.id)?.entries, [])
    }

    func testMasterExportPreservesOrderBytesAndExistingFolders() async throws {
        let manager = FileManager.default
        let parent = manager.temporaryDirectory.appending(path: UUID().uuidString)
        let songs = (0..<3).map { _ in Song(id: UUID(), date: Date(), title: "Test/Track", draft: Draft()) }
        defer {
            try? manager.removeItem(at: parent)
            for song in songs {
                try? manager.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        try manager.createDirectory(at: parent, withIntermediateDirectories: false)
        for (index, song) in songs.enumerated() {
            try manager.createDirectory(at: song.audio.deletingLastPathComponent(), withIntermediateDirectories: true)
            try wav(value: Int16(index), seconds: 1).write(to: song.audio)
        }
        let first = MusicProject(name: "One", tracks: [songs[0].id, songs[1].id])
        let second = MusicProject(name: "Two", tracks: [songs[2].id])
        var catalog = ProjectCatalog()
        try catalog.apply(.create(first), songs: songs)
        try catalog.apply(.create(second), songs: songs)
        let album = MusicAlbum(name: "../Record", entries: [.master(second.id), .master(first.id), .version(songs[0].id)])
        try catalog.apply(.album(.create(album)), songs: songs)
        try catalog.apply(.master(first.id, songs[0].id), songs: songs)
        XCTAssertThrowsError(try AlbumExport(album: album, catalog: catalog, songs: songs))
        try catalog.apply(.master(second.id, songs[2].id), songs: songs)
        try catalog.apply(.master(first.id, songs[1].id), songs: songs)
        let export = try AlbumExport(album: album, catalog: catalog, songs: songs)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await export.write(in: parent)
        }
        do {
            _ = try await cancelled.value
            XCTFail("Cancelled export must not publish files")
        } catch is CancellationError {
            XCTAssertTrue(try manager.contentsOfDirectory(atPath: parent.path).isEmpty)
        }
        let result = try await export.write(in: parent)
        XCTAssertEqual(result.lastPathComponent, "-Record")
        let another = try await export.write(in: parent)
        XCTAssertEqual(another.lastPathComponent, "-Record (2)")
        XCTAssertEqual(try Data(contentsOf: result.appending(path: "01 - Test-Track.wav")), wav(value: 2, seconds: 1))
        XCTAssertEqual(try Data(contentsOf: result.appending(path: "02 - Test-Track.wav")), wav(value: 1, seconds: 1))
        XCTAssertEqual(try Data(contentsOf: result.appending(path: "03 - Test-Track.wav")), wav(value: 0, seconds: 1))
        try manager.removeItem(at: songs[1].audio)
        do {
            _ = try await export.write(in: parent)
            XCTFail("Missing audio must prevent export")
        } catch {
            XCTAssertEqual(try manager.contentsOfDirectory(atPath: parent.path).count, 2)
        }
    }

}
