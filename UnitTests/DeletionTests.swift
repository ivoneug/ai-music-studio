// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import XCTest

final class DeletionTests: XCTestCase {

    @MainActor
    func testTrashOnlySelectedVersionAndUnloadCurrentTrack() throws {
        let manager = FileManager.default
        let trash = manager.temporaryDirectory.appending(path: UUID().uuidString)
        let repository = LibraryRepository { folder in
            try manager.moveItem(at: folder, to: trash.appending(path: folder.lastPathComponent))
        }
        let original = Song(id: UUID(), date: Date(), title: "Test", draft: Draft(), favorite: true)
        let version = Song(id: UUID(), date: Date().addingTimeInterval(1), title: "Test", draft: Draft(), sourceID: original.id)
        defer {
            for song in [original, version] {
                try? manager.removeItem(at: song.audio.deletingLastPathComponent())
            }
            try? manager.removeItem(at: trash)
        }
        try manager.createDirectory(at: trash, withIntermediateDirectories: true)
        for song in [original, version] {
            try manager.createDirectory(at: song.audio.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: song.audio)
            try Data().write(to: song.replay)
            try repository.save(song)
        }

        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: TestPlayer(), library: repository)
        provider.activate()
        provider.play(version)
        provider.trash(original)
        XCTAssertEqual(provider.state.songs, [version])
        XCTAssertEqual(try repository.songs(), [version])
        XCTAssertTrue(manager.fileExists(atPath: trash.appending(path: original.id.uuidString).appending(path: "track.json").path))
        XCTAssertTrue(provider.state.playing)
        XCTAssertEqual(provider.state.current, version)

        provider.trash(version)
        XCTAssertNil(provider.state.current)
        XCTAssertFalse(provider.state.playing)
        XCTAssertEqual(provider.state.duration, 0)
        XCTAssertTrue(provider.state.songs.isEmpty)
        XCTAssertTrue(try repository.songs().isEmpty)
    }

    @MainActor
    func testFailedMoveAndBusyStudioKeepTrack() throws {
        var attempts = 0
        let repository = LibraryRepository { _ in
            attempts += 1
            throw CocoaError(.fileWriteNoPermission)
        }
        let song = Song(id: UUID(), date: Date(), title: "Test", draft: Draft())
        let folder = song.audio.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        try Data().write(to: song.audio)
        try repository.save(song)
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: TestPlayer(), library: repository)
        provider.activate()
        provider.play(song)
        provider.trash(song)
        XCTAssertNotNil(provider.state.failure)
        XCTAssertEqual(provider.state.current, song)
        XCTAssertTrue(provider.state.playing)
        provider.install()
        provider.trash(song)
        provider.cancel()
        provider.trash(song)
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(provider.state.songs, [song])
    }

}

final class TestPlayer: PlayerServiceProtocol {
    var position: TimeInterval = 0
    var duration: TimeInterval = 0
    var playing = false

    func load(_ url: URL) throws {
        duration = 15
    }

    func load(_ data: Data) throws {
        duration = 1
    }

    func unload() {
        duration = 0
        playing = false
    }

    func compare(_ first: URL, _ second: URL, from offset: TimeInterval) throws {}
    func swapTracks() {}
    func endComparison() {}

    func toggle() {
        playing.toggle()
    }

    func seek(_ position: TimeInterval) {
        self.position = position
    }
}
