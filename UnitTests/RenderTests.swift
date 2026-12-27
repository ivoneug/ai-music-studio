// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class RenderTests: XCTestCase {

    @MainActor
    func testEmbeddedCover() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STUDIO_COVER"] == "1")
        let repository = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: ModelService(), player: PlayerService(), library: repository)
        provider.activate()
        try XCTSkipUnless(provider.state.ready && provider.state.transcriptionReady)
        let existing = provider.state.songs
        defer {
            provider.cancel()
            for song in provider.state.songs where existing.contains(song) == false {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        let draft = Draft(style: "warm electric piano, 80s pop, instrumental", duration: 15, steps: 12, seed: 42)
        _ = await render(provider) {
            provider.generate(draft)
        }
        let source = try XCTUnwrap(provider.state.current)
        let original = try Data(contentsOf: source.audio)
        let sourceReplay = try await repository.yueReplay(for: source)
        provider.select(.miniMax)
        var cover = Revision(source: source, kind: .cover)
        cover.cover.title = "New arrangement"
        cover.cover.style = "Acoustic guitar, warm double bass, ballad"
        let phases = await render(provider) {
            provider.revise(cover)
        }
        XCTAssertTrue(phases.contains(.transcribe))
        XCTAssertTrue(phases.contains(.compose))
        XCTAssertFalse(phases.contains(.score))
        let song = try XCTUnwrap(provider.state.current)
        XCTAssertEqual(song.operation, .cover)
        XCTAssertEqual(song.title, "New arrangement")
        XCTAssertEqual(song.sourceID, source.id)
        let replay = try await repository.yueReplay(for: song)
        XCTAssertTrue(ScoreParser.valid(try XCTUnwrap(replay.abc)))
        XCTAssertNotEqual(replay.semanticTokens, sourceReplay.semanticTokens)
        XCTAssertGreaterThan(try WaveformParser.peaks(url: song.audio).max() ?? 0, 0)
        XCTAssertTrue(try repository.songs().contains(song))
        cover.cover.score.shift = Transposition(semitones: 5)
        cover.cover.score.source = .saved
        let savedPhases = await render(provider) {
            provider.revise(cover)
        }
        XCTAssertFalse(savedPhases.contains(.transcribe))
        let second = try XCTUnwrap(provider.state.current)
        XCTAssertNotEqual(song.id, second.id)
        let secondReplay = try await repository.yueReplay(for: second)
        let originalScore = try XCTUnwrap(sourceReplay.abc)
        XCTAssertEqual(secondReplay.abc, try ScoreTransposer.apply(cover.cover.score.shift, to: originalScore))
        let model = StudioViewModel(provider: provider, navigation: CurrentValueSubject(nil))
        model.reuse(source)
        XCTAssertEqual(provider.state.model, .yue)
        model.draft.style = "Soft piano"
        for option in [Preservation.melody, .full] {
            model.editCopy()
            var options = try XCTUnwrap(model.copyOptions)
            let shift = Transposition(semitones: option == .melody ? 5 : 7)
            options.score = ScoreOptions(preservation: option, source: option == .melody ? .saved : .audio, shift: shift)
            model.applyCopy(options)
            let stages = await render(provider) {
                model.generate()
            }
            XCTAssertEqual(stages.contains(.transcribe), option == .full)
            XCTAssertFalse(stages.contains(.score))
            let result = try XCTUnwrap(provider.state.current)
            XCTAssertEqual(result.sourceID, source.id)
            XCTAssertEqual(result.draft.style, model.draft.style)
            XCTAssertEqual(result.draft.mode, option.mode)
            let output = try await repository.yueReplay(for: result)
            let expected = try option == .melody ? ScoreParser.melody(originalScore) : XCTUnwrap(replay.abc)
            XCTAssertEqual(output.abc, try ScoreTransposer.apply(shift, to: expected))
        }
        XCTAssertEqual(try Data(contentsOf: source.audio), original)
    }

    @MainActor
    func testEmbeddedYue() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STUDIO_YUE"] == "1")
        let repository = TestLibrary()
        let provider = StudioProvider(process: ProcessService(), models: ModelService(), player: PlayerService(), library: repository)
        provider.activate()
        XCTAssertEqual(provider.state.model, .yue)
        try XCTSkipUnless(provider.state.ready)
        var draft = Draft()
        draft.mode = .melody
        draft.style = "Warm electric piano, instrumental pop"
        draft.steps = 12
        draft.duration = 4
        draft.seed = 74
        defer {
            provider.cancel()
            for song in provider.state.songs {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        let phases = await render(provider) {
            provider.generate(draft)
        }
        XCTAssertEqual(phases, [.score, .compose, .render, .decode])
        let first = try XCTUnwrap(provider.state.current)
        let replay = try await repository.yueReplay(for: first)
        XCTAssertFalse((replay.abc ?? "").isEmpty)
        XCTAssertGreaterThan(try WaveformParser.peaks(url: first.audio).max() ?? 0, 0)
        var take = Revision(source: first, kind: .rerender)
        take.acousticSeed = "75"
        let takePhases = await render(provider) {
            provider.revise(take)
        }
        XCTAssertEqual(takePhases, [.render, .decode])
        let version = try XCTUnwrap(provider.state.current)
        let rendered = try await repository.yueReplay(for: version)
        XCTAssertEqual(version.sourceID, first.id)
        XCTAssertEqual(rendered.seed, 75)
        XCTAssertEqual(rendered.lmSeed, replay.lmSeed)
        XCTAssertEqual(rendered.semanticTokens, replay.semanticTokens)
        XCTAssertEqual(rendered.abc, replay.abc)
        XCTAssertNotEqual(try Data(contentsOf: first.audio), try Data(contentsOf: version.audio))
        var longer = Revision(source: version, kind: .extend)
        longer.duration = 6
        _ = await render(provider) {
            provider.revise(longer)
        }
        let extended = try XCTUnwrap(provider.state.current)
        let continuation = try await repository.codes(for: extended)
        XCTAssertTrue(continuation.hasPrefix(replay.semanticTokens + ","))
        _ = await render(provider) {
            provider.revise(Revision(source: version, kind: .remaster))
        }
        let master = try XCTUnwrap(provider.state.current)
        let codes = try await repository.codes(for: master)
        XCTAssertEqual(codes, replay.semanticTokens)
        XCTAssertEqual(master.draft.renderSeed, 75)
        XCTAssertEqual(extended.draft.renderSeed, 75)
        XCTAssertEqual(provider.state.songs.count, 4)
    }

    @MainActor
    func testEmbeddedRender() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STUDIO_RENDER"] == "1")
        let models = ModelService()
        XCTAssertTrue(models.ready(.miniMax))
        let provider = StudioProvider(
            process: ProcessService(),
            models: models,
            player: PlayerService(),
            library: TestLibrary()
        )
        provider.activate()
        provider.select(.miniMax)
        var draft = Draft(model: .miniMax)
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
        if ProcessInfo.processInfo.environment["STUDIO_COVER"] == "1", models.ready(.yue) {
            var cover = Revision(source: track, kind: .cover)
            cover.cover.score.source = .file
            cover.cover.score.notation = """
            X:1
            T:
            M:4/4
            L:1/4
            Q:1/4=120
            K:C
            "C"CDEF|"G"GABG|
            """
            cover.cover.style = "Soft piano"
            let phases = await render(provider) {
                provider.revise(cover)
            }
            XCTAssertFalse(phases.contains(.transcribe))
            let result = try XCTUnwrap(provider.state.current)
            XCTAssertEqual(result.draft.engine, .yue)
            XCTAssertEqual(result.sourceID, track.id)
            let saved = try await TestLibrary().yueReplay(for: result)
            XCTAssertEqual(saved.abc, cover.cover.score.notation)
        }
    }

    @MainActor
    func testReinterpretSection() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STUDIO_RENDER"] == "1")
        let repository = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: ModelService(), player: PlayerService(), library: repository)
        provider.activate()
        provider.select(.miniMax)
        try XCTSkipUnless(provider.state.ready)
        var draft = Draft(model: .miniMax)
        draft.style = "Synthwave, 118 BPM"
        draft.steps = 12
        draft.duration = 4
        draft.seed = 74
        let existing = provider.state.songs
        defer {
            provider.closeEditor()
            for song in provider.state.songs where existing.contains(song) == false {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        _ = await render(provider) {
            provider.generate(draft)
        }
        let source = try XCTUnwrap(provider.state.current)
        let edit = SectionEdit(range: 25..<75, prompt: "Warm analog pads, 118 BPM", seed: 126, fade: 0.4)
        _ = await render(provider) {
            provider.reinterpret(source, edit: edit)
        }
        XCTAssertEqual(provider.state.takes.map(\.edit.seed), [126])
        let take = try XCTUnwrap(provider.state.takes.first)
        let previewed = await provider.apply(take, fade: 0.3, save: false)
        XCTAssertTrue(previewed)
        let saved = await provider.apply(take, fade: 0.3, save: true)
        XCTAssertTrue(saved)
        let version = try XCTUnwrap(provider.state.current)
        XCTAssertEqual(version.sourceID, source.id)
        XCTAssertEqual(version.edit?.fade, 0.3)
        let original = try Data(contentsOf: source.audio)
        let edited = try Data(contentsOf: version.audio)
        XCTAssertNotEqual(original, edited)
        XCTAssertEqual(original.count, edited.count)
        XCTAssertEqual(original.prefix(44 + 44100 * 4), edited.prefix(44 + 44100 * 4))
        XCTAssertEqual(original.dropFirst(44 + 44100 * 3 * 4), edited.dropFirst(44 + 44100 * 3 * 4))
        let codes = try await repository.codes(for: source)
        let updated = try await repository.codes(for: version)
        let before = codes.split(separator: ",")
        let after = updated.split(separator: ",")
        XCTAssertEqual(before.count, after.count)
        XCTAssertEqual(before.prefix(26 * 8), after.prefix(26 * 8))
        XCTAssertEqual(before.dropFirst(76 * 8), after.dropFirst(76 * 8))
        for index in stride(from: 0, to: min(before.count, after.count), by: 8) {
            XCTAssertEqual(before[index], after[index])
        }
        for offset in 1...7 {
            let changed = stride(from: offset, to: 76 * 8, by: 8).contains { before[$0] != after[$0] }
            XCTAssertTrue(changed)
        }
        XCTAssertNotEqual(codes, updated)
        XCTAssertFalse(Revision(source: version, kind: .extend).valid)
        provider.closeEditor()
        XCTAssertFalse(FileManager.default.fileExists(atPath: take.folder.path))
        XCTAssertTrue(try repository.songs().contains(version))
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
        guard provider.state.busy else {
            subscription.cancel()
            completion.fulfill()
            XCTFail("Render did not start")
            return []
        }
        await fulfillment(of: [completion], timeout: 300)
        subscription.cancel()
        XCTAssertNil(provider.state.failure)
        return stages
    }

}

private struct TestLibrary: LibraryRepositoryProtocol {

    func loadCatalog() throws -> ProjectCatalog { ProjectCatalog() }
    func saveCatalog(_ catalog: ProjectCatalog) throws {}

    func songs() throws -> [Song] {
        []
    }

    func save(_ song: Song) throws {}

    func trash(_ song: Song) throws {
        XCTFail("Unexpected deletion during rendering")
    }

}
