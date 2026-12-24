// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class RenderTests: XCTestCase {

    @MainActor
    func testEmbeddedRender() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STUDIO_RENDER"] == "1")
        let models = ModelService()
        XCTAssertTrue(models.ready)
        let provider = StudioProvider(
            process: ProcessService(),
            models: models,
            player: PlayerService(),
            library: TestLibrary()
        )
        provider.activate()
        var draft = Draft()
        draft.style = "Instrumental synthwave, analog bass and neon pads, 118 BPM"
        draft.duration = 4
        draft.steps = 12
        draft.seed = 74
        defer {
            provider.cancel()
            for song in provider.state.songs {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        let stages = await render(provider) {
            provider.generate(draft)
        }
        XCTAssertEqual(stages, [.compose, .render, .decode])
        let track = try XCTUnwrap(provider.state.current)
        XCTAssertGreaterThan(provider.state.duration, 0)
        let peaks = try WaveformParser.peaks(url: track.audio)
        XCTAssertGreaterThan(peaks.max() ?? 0, 0)
        let original = try await TestLibrary().codes(for: track)
        var longer = Revision(source: track, kind: .extend)
        longer.duration = 6
        _ = await render(provider) {
            provider.revise(longer)
        }
        let extended = try XCTUnwrap(provider.state.current)
        let continuation = try await TestLibrary().codes(for: extended)
        XCTAssertTrue(continuation.hasPrefix(original + ","))
        let replay = await render(provider) {
            provider.revise(Revision(source: track, kind: .remaster))
        }
        XCTAssertEqual(replay, [.render, .decode])
        let master = try XCTUnwrap(provider.state.current)
        let codes = try await TestLibrary().codes(for: master)
        XCTAssertEqual(master.draft.steps, 30)
        XCTAssertEqual(master.sourceID, track.id)
        XCTAssertEqual(codes, original)
        XCTAssertEqual(provider.state.songs.count, 3)
        XCTAssertTrue(FileManager.default.fileExists(atPath: track.audio.path))
    }

    @MainActor
    private func render(_ provider: StudioProvider, start: () -> Void) async -> Set<RenderProgress.Phase> {
        let completion = expectation(description: "Render finished")
        var stages = Set<RenderProgress.Phase>()
        let subscription = provider.publisher
            .sink { [weak provider] in
                guard let state = provider?.state else {
                    return
                }
                if let progress = state.progress {
                    stages.insert(progress.phase)
                }
                if state.busy == false {
                    completion.fulfill()
                }
            }
        start()
        await fulfillment(of: [completion], timeout: 300)
        subscription.cancel()
        XCTAssertNil(provider.state.failure)
        return stages
    }

}

private struct TestLibrary: LibraryRepositoryProtocol {

    func songs() throws -> [Song] {
        []
    }

    func save(_ song: Song) throws {}

    func trash(_ song: Song) throws {
        XCTFail("Unexpected deletion during rendering")
    }

}
