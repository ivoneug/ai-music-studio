// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import XCTest

final class LibraryQueryTests: XCTestCase {

    func testSearchAcrossFieldsAndCombineFilters() {
        let draft = Draft(style: "Rhodes", lyrics: "Midnight", steps: 12, model: .yue)
        let song = Song(id: UUID(), date: Date(), title: "Ночь", draft: draft, operation: .cover, note: "Мягкий голос")
        let other = Song(id: UUID(), date: Date(), title: "Ночь", draft: Draft())
        let songs = [other, song]
        var query = LibraryQuery(text: "НОЧЬ rhodes  midnight голос")
        XCTAssertEqual(query.results(in: songs), [song])
        query = LibraryQuery(text: "Ночь", engine: .yue, quality: 12, kind: .cover)
        XCTAssertEqual(query.results(in: songs), [song])
        query.engine = .miniMax
        XCTAssertTrue(query.results(in: songs).isEmpty)
        query.engine = nil
        query.quality = 60
        XCTAssertTrue(query.results(in: songs).isEmpty)
        query.quality = nil
        query.kind = .generation
        XCTAssertEqual(query.results(in: songs), [other])
        XCTAssertEqual(LibraryQuery(text: "  ").results(in: songs), songs)
    }

    @MainActor
    func testNoteIsStoredOnlyOnSelectedVersionAndCanBeRemoved() throws {
        let song = Song(id: UUID(), date: Date(), title: "Original", draft: Draft())
        let copy = Song(id: UUID(), date: Date(), title: "Copy", draft: Draft(), sourceID: song.id)
        let repository = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: TestPlayer(), library: repository)
        defer { clean([song, copy]) }
        for item in [song, copy] {
            try prepare(item, seconds: 1)
            try repository.save(item)
        }
        provider.state.songs = [song, copy]
        provider.state.current = copy
        provider.favorite(copy)
        XCTAssertTrue(provider.saveNote("  Keep this take  ", for: copy))
        XCTAssertEqual(provider.state.current?.note, "Keep this take")
        XCTAssertEqual(provider.state.current?.favorite, true)
        let saved = try repository.songs()
        XCTAssertEqual(saved.first(where: { $0.id == copy.id })?.note, "Keep this take")
        XCTAssertNil(saved.first(where: { $0.id == song.id })?.note)
        XCTAssertTrue(provider.saveNote("  ", for: copy))
        XCTAssertNil(try repository.songs().first(where: { $0.id == copy.id })?.note)
    }

    @MainActor
    func testSilentComparisonUsesCommonDurationAndKeepsPosition() async throws {
        let first = Song(id: UUID(), date: Date(), title: "A", draft: Draft())
        let second = Song(id: UUID(), date: Date(), title: "B", draft: Draft())
        let player = PlayerService()
        defer {
            player.unload()
            clean([first, second])
        }
        try prepare(first, seconds: 6)
        try prepare(second, seconds: 8)
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: player, library: LibraryRepository())
        provider.state.songs = [first, second]
        XCTAssertFalse(provider.compare(first.id, first.id))
        XCTAssertTrue(provider.compare(first.id, second.id))
        XCTAssertEqual(provider.state.duration, 6, accuracy: 0.01)
        XCTAssertTrue(provider.state.playing)
        provider.play(first)
        provider.seek(1.25)
        provider.listen(second.id)
        XCTAssertFalse(provider.state.playing)
        XCTAssertEqual(provider.state.current, second)
        XCTAssertEqual(player.position, 1.25, accuracy: 0.01)
        provider.play(second)
        let started = expectation(for: NSPredicate { _, _ in player.position > 1.3 }, evaluatedWith: player)
        await fulfillment(of: [started], timeout: 2)
        let position = player.position
        provider.listen(first.id)
        XCTAssertEqual(player.position, position, accuracy: 0.03)
        XCTAssertTrue(provider.state.playing)
        provider.listen(second.id)
        provider.seek(5.8)
        let finished = expectation(for: NSPredicate { _, _ in !player.playing }, evaluatedWith: player)
        await fulfillment(of: [finished], timeout: 2)
        XCTAssertEqual(player.position, 0, accuracy: 0.01)
        provider.endComparison()
        XCTAssertNil(provider.state.comparison)
        XCTAssertEqual(provider.state.duration, 8, accuracy: 0.01)
        XCTAssertEqual(provider.state.current, second)
    }

    private func prepare(_ song: Song, seconds: Int) throws {
        try FileManager.default.createDirectory(at: song.audio.deletingLastPathComponent(), withIntermediateDirectories: true)
        try wav(value: 0, seconds: seconds).write(to: song.audio)
    }

    private func clean(_ songs: [Song]) {
        for song in songs {
            try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
        }
    }

}
