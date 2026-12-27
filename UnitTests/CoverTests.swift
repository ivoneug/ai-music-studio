// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class CoverTests: XCTestCase {

    private let score = """
    X:1
    T:Song
    M:4/4
    L:1/4
    K:Dm
    V: Vocal
    "Dm"D E F A|"Gm"G2 D2|
    """

    func testABCValidation() async throws {
        XCTAssertTrue(ScoreParser.valid(score))
        XCTAssertFalse(ScoreParser.valid("K:C\nCDEF|"))
        XCTAssertFalse(ScoreParser.valid("K:C\n\"Am\"z4|"))
        XCTAssertFalse(ScoreParser.valid("K:C\n% \"C\"CDEF|"))
        XCTAssertFalse(ScoreParser.valid("K:C\nV: Vocal name=\"Am\"\nDEFG|"))
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: url)
        }
        try Data(score.utf8).write(to: url)
        let imported = try await ScoreParser.read(url)
        XCTAssertEqual(imported, score)
    }

    func testCoverOfMiniMaxUsesOnlyScoreAndPreservesLyrics() throws {
        let draft = Draft(style: "Pop", lyrics: "Verse", instrumental: false, duration: 60, steps: 30, seed: 56, model: .miniMax)
        let source = Song(id: UUID(), date: Date(), title: "Test", draft: draft)
        var cover = Revision(source: source, kind: .cover)
        XCTAssertTrue(cover.valid)
        cover.cover.source = .saved
        XCTAssertFalse(cover.valid)
        cover.cover.source = .file
        XCTAssertFalse(cover.valid)
        cover.cover.notation = score
        cover.cover.style = "Piano"
        cover.cover.seed = "99"
        XCTAssertTrue(cover.valid)
        XCTAssertEqual(cover.draft.engine, .yue)
        XCTAssertEqual(cover.draft.duration, 60)
        let payload = try cover.draft.requestData(operation: .cover, score: score)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        XCTAssertEqual(json["style"] as? String, "Piano")
        XCTAssertEqual(json["lyrics"] as? String, draft.lyrics)
        XCTAssertEqual(json["seed"] as? Int, 99)
        XCTAssertEqual(json["lm_seed"] as? Int, 99)
        XCTAssertEqual(json["abc"] as? String, score)
        XCTAssertEqual(json["cot"] as? String, "full")
        XCTAssertNil(json["semantic_tokens"])
        XCTAssertNil(json["source_tokens"])
        XCTAssertThrowsError(try cover.draft.requestData(operation: .cover))
        XCTAssertThrowsError(try cover.draft.requestData(audioCodes: "1", operation: .cover, score: score))
        cover.cover.style = "  "
        XCTAssertFalse(cover.valid)
    }

    func testScoreAvailabilityAndProgress() {
        var draft = Draft(style: "Pop", seed: 21, acousticSeed: 52)
        for mode in Composition.allCases {
            draft.mode = mode
            let song = Song(id: UUID(), date: Date(), title: "Test", draft: draft)
            var cover = Revision(source: song, kind: .cover)
            XCTAssertTrue(cover.valid)
            XCTAssertEqual(cover.draft.mode, .auto)
            XCTAssertEqual(cover.draft.renderSeed, 21)
            cover.cover.source = .saved
            XCTAssertEqual(cover.valid, mode == .auto)
        }
        XCTAssertEqual(ProgressParser.parse("[SheetSage] Decoding 300/5120")?.phase, .transcribe)
    }

    @MainActor
    func testCancelBeforeTranscription() async {
        let source = Song(id: UUID(), date: Date(), title: "Test", draft: Draft(style: "Jazz"))
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository()
        )
        provider.state.songs = [source]
        let stopped = expectation(description: "Stopped")
        let subscription = provider.publisher.sink {
            if provider.state.busy == false {
                stopped.fulfill()
            }
        }
        provider.revise(Revision(source: source, kind: .cover))
        XCTAssertTrue(provider.state.busy)
        provider.cancel()
        await fulfillment(of: [stopped], timeout: 5)
        subscription.cancel()
        XCTAssertEqual(provider.state.songs, [source])
        XCTAssertNil(provider.state.failure)
    }

}
