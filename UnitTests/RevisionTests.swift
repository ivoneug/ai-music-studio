// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class RevisionTests: XCTestCase {

    @MainActor
    func testBusyStudioRejectsSeedChangesAndReuse() {
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository()
        )
        let model = StudioViewModel(provider: provider, navigation: CurrentValueSubject(nil))
        model.enterSeed("123")
        var other = Draft()
        other.seed = 456
        other.title = "Other"
        let song = Song(id: UUID(), date: Date(), title: other.title, draft: other)
        model.draft.instrumental = false
        model.draft.lyrics = "Original lyrics"
        model.draft.style = "Piano"
        let original = model.draft
        provider.install()
        defer {
            provider.cancel()
        }
        XCTAssertTrue(provider.state.busy)
        model.draft.lyrics = "Late input"
        model.draft.style = "Rock"
        model.draft.instrumental = true
        model.draft.duration = 90
        model.draft.steps = 60
        XCTAssertEqual(model.draft, original)
        model.enterSeed("789")
        model.rollSeed()
        model.toggleSeed()
        model.reuse(song)
        XCTAssertFalse(model.seed.locked)
        XCTAssertEqual(model.seed.value, 123)
        XCTAssertTrue(model.draft.title.isEmpty)
    }

    func testRollLockAndReuse() throws {
        var selection = SeedSelection()
        let shown = try XCTUnwrap(selection.value)
        XCTAssertEqual(selection.next(), shown)
        let second = try XCTUnwrap(selection.next())
        XCTAssertNotEqual(shown, second)
        selection.toggle()
        XCTAssertEqual(selection.next(), second)
        selection.roll()
        selection.enter("invalid")
        XCTAssertEqual(selection.value, second)
        selection.toggle()
        selection.roll()
        XCTAssertNotEqual(selection.value, second)
        XCTAssertEqual(selection.next(), selection.value)
        selection.enter("4294967296")
        XCTAssertNil(selection.value)
        selection.toggle()
        XCTAssertFalse(selection.locked)
        selection.enter("4")
        selection.enter("42")
        XCTAssertEqual(selection.value, 42)
        XCTAssertFalse(selection.locked)
        selection.enter("4294967295")
        selection.toggle()
        XCTAssertEqual(selection.next(), UInt32.max)
        XCTAssertEqual(selection.next(), UInt32.max)
        selection.toggle()
        XCTAssertNotEqual(selection.next(), UInt32.max)
    }

    func testLegacySongAndRevisionLimits() throws {
        let data = Data(#"{"title":"Test","style":"rock","lyrics":"","instrumental":true,"duration":60,"steps":12}"#.utf8)
        let draft = try JSONDecoder().decode(Draft.self, from: data)
        XCTAssertEqual(draft.resolvedSeed, 42)
        let song = Song(id: UUID(), date: Date(), title: draft.title, draft: draft)
        var longer = Revision(source: song, kind: .extend)
        XCTAssertTrue(longer.valid)
        XCTAssertEqual(longer.draft.duration, 120)
        XCTAssertEqual(longer.draft.seed, 42)
        longer.duration = 60
        XCTAssertFalse(longer.valid)
        longer.duration = 301
        XCTAssertFalse(longer.valid)
        var master = Revision(source: song, kind: .remaster)
        XCTAssertEqual(master.draft.duration, 60)
        XCTAssertEqual(master.draft.steps, 30)
        master.steps = 12
        XCTAssertFalse(master.valid)
        var maximum = draft
        maximum.duration = 0
        maximum.steps = 60
        let full = Song(id: UUID(), date: Date(), title: draft.title, draft: maximum)
        XCTAssertFalse(Revision(source: full, kind: .extend).valid)
        XCTAssertFalse(Revision(source: full, kind: .remaster).valid)
    }

    func testSeedsAndReplayPayload() throws {
        var draft = Draft()
        draft.seed = 123456789
        let data = try draft.requestData(audioCodes: "1,2,3")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["lm_seed"] as? Int, 123456789)
        XCTAssertEqual(json["seed"] as? Int, 123456789)
        XCTAssertEqual(json["audio_codes"] as? String, "1,2,3")
        let fresh = try XCTUnwrap(JSONSerialization.jsonObject(with: draft.requestData()) as? [String: Any])
        XCTAssertNil(fresh["audio_codes"])
    }

    func testLibraryRoundTrip() async throws {
        let repo = LibraryRepository()
        var draft = Draft()
        draft.seed = 123
        let song = Song(id: UUID(), date: Date(), title: "Test", draft: draft)
        let folder = song.audio.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        try Data().write(to: song.audio)
        try repo.save(song)
        XCTAssertTrue(try repo.songs().contains(song))
        do {
            _ = try await repo.codes(for: song)
            XCTFail("Missing replay must not silently regenerate")
        } catch {
            XCTAssertFalse(FileManager.default.fileExists(atPath: song.replay.path))
        }
    }

}

private struct OfflineModels: ModelServiceProtocol {
    let ready = false

    func install(update: @escaping @Sendable (Int, Int) async -> Void) async throws {}
}
