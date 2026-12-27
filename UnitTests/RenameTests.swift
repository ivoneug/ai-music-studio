// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class RenameTests: XCTestCase {

    @MainActor
    func testRenamePersistsWithoutChangingAudioOrOpenDraft() throws {
        let library = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: PlayerService(), library: library)
        let model = StudioViewModel(provider: provider, navigation: CurrentValueSubject(nil))
        let draft = Draft(title: "Original", style: "Piano", seed: 56)
        let source = Song(id: UUID(), date: Date(), title: draft.title, draft: draft, sourceID: UUID(), operation: .cover)
        let folder = source.audio.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let audio = Data([1, 2, 3])
        try audio.write(to: source.audio)
        try library.save(source)
        provider.state.songs = [source]
        provider.state.current = source
        model.reuse(source)
        model.draft.title = "Work in progress"
        model.favorite(source)
        XCTAssertFalse(model.rename(source, to: "  \n"))
        XCTAssertEqual(provider.state.current?.title, source.title)
        XCTAssertTrue(model.rename(source, to: "  Ночная песня  "))
        let saved = try XCTUnwrap(library.songs().first { $0.id == source.id })
        XCTAssertEqual(saved.title, "Ночная песня")
        XCTAssertEqual(saved.draft.title, saved.title)
        XCTAssertTrue(saved.favorite)
        XCTAssertEqual(saved.sourceID, source.sourceID)
        XCTAssertEqual(saved.draft.seed, source.draft.seed)
        XCTAssertEqual(saved.date, source.date)
        XCTAssertEqual(try Data(contentsOf: saved.audio), audio)
        XCTAssertEqual(model.state.current, saved)
        XCTAssertEqual(model.copiedSong, saved)
        XCTAssertEqual(model.draft.title, "Work in progress")
        model.reuse(saved)
        XCTAssertEqual(model.draft.title, saved.title)
    }

    @MainActor
    func testFailedSaveLeavesOriginalTitle() {
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository()
        )
        let song = Song(id: UUID(), date: Date(), title: "Original", draft: Draft())
        provider.state.songs = [song]
        provider.state.current = song
        XCTAssertNil(provider.rename(song, to: "Missing folder"))
        XCTAssertEqual(provider.state.songs, [song])
        XCTAssertEqual(provider.state.current, song)
        XCTAssertNotNil(provider.state.failure)
    }

}
