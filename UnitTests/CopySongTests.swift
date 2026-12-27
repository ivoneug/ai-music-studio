// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class CopySongTests: XCTestCase {

    private let source = Song(
        id: UUID(),
        date: Date(),
        title: "Test",
        draft: Draft(title: "Test", style: "Pop", lyrics: "Verse", instrumental: false, duration: 60, seed: 42)
    )

    @MainActor
    func testMelodyOnlyFileRequiresEditor() throws {
        let model = makeModel()
        model.beginCopy(source)
        var options = try XCTUnwrap(model.copyOptions)
        options.score = ScoreOptions(preservation: .melody, source: .file, notation: "K:G\nGABd|", filename: "intro.abc")
        model.applyCopy(options)
        model.editCopy()
        let reopened = try XCTUnwrap(model.copyOptions)
        XCTAssertEqual(reopened.score.source, .file)
        XCTAssertEqual(reopened.score.filename, "intro.abc")
        XCTAssertEqual(reopened.score.notation, options.score.notation)
        var cover = Revision(source: source, kind: .cover)
        cover.cover.score = reopened.score
        XCTAssertFalse(cover.valid)
        XCTAssertEqual(model.preservation, .melody)
        cover.cover.score.preservation = .full
        XCTAssertFalse(cover.valid)
        cover.cover.score.preservation = .off
        XCTAssertFalse(cover.valid)
        XCTAssertFalse(cover.cover.score.transcribes)
    }

    @MainActor
    func testCopyCancelAndReconfigure() throws {
        let model = makeModel()
        model.draft.style = "Existing"
        model.beginCopy(source)
        var options = try XCTUnwrap(model.copyOptions)
        options.score.preservation = .full
        options.score.shift.semitones = 7
        model.copyOptions = nil
        model.applyCopy(options)
        XCTAssertEqual(model.draft.style, "Existing")
        XCTAssertNil(model.copiedSong)
        model.beginCopy(source)
        options = try XCTUnwrap(model.copyOptions)
        options.score.preservation = .full
        options.score.shift.semitones = 7
        model.applyCopy(options)
        XCTAssertEqual(model.copiedSong, source)
        XCTAssertEqual(model.preservation, .full)
        XCTAssertEqual(model.shift.semitones, 7)
        XCTAssertTrue(model.seed.locked)
        model.draft.lyrics = "Edited"
        model.draft.style = "Piano"
        model.editCopy()
        var edit = try XCTUnwrap(model.copyOptions)
        XCTAssertTrue(edit.editing)
        XCTAssertEqual(edit.score.shift.semitones, 7)
        edit.score.preservation = .off
        model.applyCopy(edit)
        XCTAssertEqual(model.draft.lyrics, "Edited")
        XCTAssertEqual(model.draft.style, "Piano")
        XCTAssertEqual(model.shift, Transposition())
        XCTAssertEqual(model.preservation, .off)
    }

    @MainActor
    func testHomeRetainsDraftAndNewSongClearsIt() {
        let navigation = CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>(nil)
        let model = makeModel(navigation)
        model.reuse(source)
        model.preserve(.full)
        model.transpose(Transposition(semitones: 5))
        let previous = model.draftID
        model.open(.library)
        model.open(.home)
        XCTAssertEqual(model.draft, source.draft)
        XCTAssertEqual(model.shift.semitones, 5)
        XCTAssertEqual(previous, model.draftID)
        model.open(.favorites)
        model.newSong()
        XCTAssertEqual(navigation.value, .home)
        XCTAssertNotEqual(previous, model.draftID)
        XCTAssertEqual(model.draft, Draft())
        XCTAssertNil(model.copiedSong)
        XCTAssertFalse(model.seed.locked)
        XCTAssertEqual(model.preservation, .off)
        XCTAssertEqual(model.shift, Transposition())
    }

    @MainActor
    private func makeModel(_ navigation: CurrentValueSubject<RootCoordinator.NavigationEvent?, Never> = .init(nil)) -> StudioViewModel {
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository()
        )
        return StudioViewModel(provider: provider, navigation: navigation)
    }

}
