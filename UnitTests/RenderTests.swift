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
        defer {
            subscription.cancel()
            provider.cancel()
            if let song = provider.state.current {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        provider.generate(draft)
        await fulfillment(of: [completion], timeout: 300)
        XCTAssertNil(provider.state.failure)
        XCTAssertEqual(stages, [.compose, .render, .decode])
        let track = try XCTUnwrap(provider.state.current)
        XCTAssertGreaterThan(provider.state.duration, 0)
        let peaks = try WaveformParser.peaks(url: track.audio)
        XCTAssertGreaterThan(peaks.max() ?? 0, 0)
    }

}

private struct TestLibrary: LibraryRepositoryProtocol {

    func songs() throws -> [Song] {
        []
    }

    func save(_ song: Song) throws {}

}
