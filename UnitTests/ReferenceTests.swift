// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class ReferenceTests: XCTestCase {

    @MainActor
    func testSelectionPreviewAndDraftReset() async throws {
        let input = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
        let bytes = wav(value: 2, seconds: 6)
        try bytes.write(to: input)
        defer { try? FileManager.default.removeItem(at: input) }
        let source = try await ReferenceSource.read(input)
        XCTAssertEqual(source.frames, 150)
        let info = ReferenceInfo(mode: .continuation, range: 25..<125)
        let reference = AudioReference(source: source, info: info)
        XCTAssertTrue(reference.valid)
        let clip = try await SectionMixer.clip(source: source.audio, range: info.range)
        XCTAssertEqual(clip.suffix(64000), bytes.suffix(64000))
        XCTAssertEqual(try Data(contentsOf: input), bytes)
        let repo = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: OfflineModels(), player: TestPlayer(), library: repo)
        let model = StudioViewModel(provider: provider, navigation: CurrentValueSubject(nil))
        model.applyReference(reference)
        model.draft.duration = 4
        XCTAssertFalse(model.referenceFits)
        model.draft.duration = 5
        XCTAssertTrue(model.referenceFits)
        model.select(.miniMax)
        XCTAssertNil(model.reference)
        model.select(.yue)
        model.applyReference(reference)
        model.newSong()
        XCTAssertNil(model.reference)
    }

    @MainActor
    func testEmbeddedReference() async throws {
        guard let path = ProcessInfo.processInfo.environment["STUDIO_REFERENCE"] else {
            throw XCTSkip("Set STUDIO_REFERENCE to a local recording at least eight seconds long")
        }
        let url = URL(fileURLWithPath: path)
        let source = try await ReferenceSource.read(url)
        XCTAssertGreaterThanOrEqual(source.frames, 175)
        let repository = LibraryRepository()
        let provider = StudioProvider(process: ProcessService(), models: ModelService(), player: PlayerService(), library: repository)
        provider.activate()
        let existing = provider.state.songs
        defer {
            provider.cancel()
            for song in provider.state.songs where existing.contains(song) == false {
                try? FileManager.default.removeItem(at: song.audio.deletingLastPathComponent())
            }
        }
        for mode in ReferenceInfo.Mode.allCases {
            let info = ReferenceInfo(mode: mode, range: 25..<175)
            let reference = AudioReference(source: source, info: info)
            let draft = Draft(style: "soft piano, instrumental", duration: 8, steps: 12, seed: 42, composition: mode.composition)
            let completion = expectation(description: mode.rawValue)
            let subscription = provider.publisher.sink {
                if provider.state.busy == false {
                    completion.fulfill()
                }
            }
            provider.generate(draft, reference: reference)
            XCTAssertTrue(provider.state.busy)
            await fulfillment(of: [completion], timeout: 240)
            subscription.cancel()
            XCTAssertNil(provider.state.failure)
            let song = try XCTUnwrap(provider.state.current)
            XCTAssertEqual(song.reference, info)
            let request = song.audio.deletingLastPathComponent().appending(path: "request.json")
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: request)) as? [String: Any])
            let replay = try await repository.yueReplay(for: song)
            XCTAssertEqual(replay.semanticTokens.split(separator: ",").count, 200)
            if mode == .continuation {
                let prefix = try XCTUnwrap(json["source_tokens"] as? String)
                XCTAssertEqual(prefix.split(separator: ",").count, info.range.count)
                XCTAssertTrue(replay.semanticTokens.hasPrefix(prefix + ","))
            } else {
                XCTAssertEqual(replay.abc, try XCTUnwrap(json["abc"] as? String))
            }
            XCTAssertGreaterThan(try WaveformParser.peaks(url: song.audio).max() ?? 0, 0)
        }
    }

}
