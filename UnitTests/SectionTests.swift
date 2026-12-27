// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import XCTest

final class SectionTests: XCTestCase {

    @MainActor
    func testSelectionPlaybackAndSwitchingToOriginal() async throws {
        let song = Song(id: UUID(), date: Date(), title: "Test", draft: Draft())
        let folder = song.audio.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let player = PlayerService()
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository(),
            previewPlayer: player
        )
        defer {
            provider.closeEditor()
            try? FileManager.default.removeItem(at: folder)
        }
        let audio = wav(value: 0, seconds: 3)
        try audio.write(to: song.audio)
        let selection = StudioPreview.selection(song.audio, 0..<31)
        provider.audition(selection)
        await provider.previewTask?.value
        XCTAssertEqual(player.duration, 1.24, accuracy: 0.0001)
        XCTAssertEqual(provider.state.previewing, selection)
        provider.audition(.full(song.audio))
        await provider.previewTask?.value
        XCTAssertEqual(player.duration, 3, accuracy: 0.0001)
        XCTAssertEqual(provider.state.previewing, .full(song.audio))
        provider.audition(selection)
        let pending = provider.previewTask
        provider.audition(nil)
        await pending?.value
        XCTAssertNil(provider.state.previewing)
        XCTAssertFalse(player.playing)
        XCTAssertEqual(try Data(contentsOf: song.audio), audio)
    }

    func testSelectionContainsOnlyRequestedSamples() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: url)
        }
        var audio = wav(value: 250, seconds: 3)
        audio.replaceSubrange(44..<16044, with: wav(value: -500, seconds: 1).dropFirst(44))
        try audio.write(to: url)
        let intro = try await SectionMixer.clip(source: url, range: 0..<25)
        XCTAssertEqual(intro, wav(value: -500, seconds: 1))
        let middle = try await SectionMixer.clip(source: url, range: 25..<50)
        XCTAssertEqual(middle, wav(value: 250, seconds: 1))
    }

    func testInteriorSelectionAndBeatSnap() {
        let music = MusicAnalysis(peaks: [], duration: 10, bpm: 120, key: nil, beatOffset: 0)
        var selection = SectionSelection()
        selection.restore(0..<125, limit: music.lastFrame)
        selection.relocate(start: 98, limit: music.lastFrame)
        XCTAssertEqual(selection.range, 98..<223)
        selection.adjustingStart = true
        selection.snap(music)
        XCTAssertEqual(selection.range, 100..<223)
        selection.adjustingStart = false
        selection.snap(music)
        XCTAssertEqual(selection.range, 100..<225)
        selection.move(to: 99, limit: music.lastFrame)
        XCTAssertEqual(selection.range, 100..<125)
        selection.relocate(start: 500, limit: music.lastFrame)
        XCTAssertEqual(selection.range, 224..<249)
        selection.restore(500..<600, limit: 26)
        XCTAssertEqual(selection.range, 1..<26)
    }

    func testHistorySurvivesReopening() throws {
        let song = Song(id: UUID(), date: Date(), title: "Test", draft: Draft(seed: 123))
        let folder = song.audio.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
        }
        let repository = LibraryRepository()
        XCTAssertEqual(try repository.history(for: song), [])
        let first = SectionEdit(range: 0..<125, prompt: "Soft", seed: 0, fade: 0)
        let second = SectionEdit(range: 40..<75, prompt: "Soft.", seed: .max, fade: 0.1)
        try repository.saveHistory([first, second], for: song)
        XCTAssertEqual(try LibraryRepository().history(for: song), [first, second])
        XCTAssertEqual(second.draft(for: song).resolvedSeed, UInt32.max)
        XCTAssertEqual(song.draft.resolvedSeed, 123)
    }

    func testInteriorFeedbackRemainsUnchanged() throws {
        let section = try SectionCodes(original: codes(1, frames: 100), range: 25..<50)
        let row = "1,2,2,2,2,2,2,2"
        let generated = Array(repeating: row, count: 26).joined(separator: ",")
        let updated = try section.replacing(with: generated)
        let changed = Array(repeating: row, count: 25).joined(separator: ",")
        XCTAssertEqual(updated.full, [codes(1, frames: 26), changed, codes(1, frames: 49)].joined(separator: ","))
        XCTAssertEqual(updated.window, [codes(1, frames: 1), changed, codes(1, frames: 49)].joined(separator: ","))
    }

    func testCodeRangeAndContext() throws {
        let original = codes(1, frames: 500)
        let section = try SectionCodes(original: original, range: 0..<271)
        XCTAssertEqual(section.reference, codes(1, frames: 272))
        let replacement = Array(repeating: "1,2,2,2,2,2,2,2", count: 272).joined(separator: ",")
        let edited = try section.replacing(with: replacement)
        XCTAssertEqual(edited.full, replacement + "," + codes(1, frames: 228))
        XCTAssertEqual(edited.window, replacement + "," + codes(1, frames: 129))
        XCTAssertEqual(edited.duration, 16)
        XCTAssertThrowsError(try section.replacing(with: codes(2, frames: 272)))
        XCTAssertThrowsError(try section.replacing(with: codes(1, frames: 271)))
        XCTAssertThrowsError(try SectionCodes(original: original, range: 80..<500))
        XCTAssertThrowsError(try SectionCodes(original: "bad", range: 0..<25))
        XCTAssertThrowsError(try SectionCodes(original: codes(1024, frames: 50), range: 0..<25))
    }

    func testReinterpretKeepsOriginalLyricsAndExactCaption() throws {
        let original = Draft(lyrics: "Verse", instrumental: false, steps: 60, model: .miniMax)
        let source = Song(id: UUID(), date: Date(), title: "Test", draft: original)
        let edit = SectionEdit(range: 0..<271, prompt: "Electric piano", seed: 102, fade: 0.32)
        let draft = edit.draft(for: source)
        XCTAssertEqual(draft.steps, 60)
        XCTAssertEqual(draft.lyrics, "Verse")
        XCTAssertEqual(draft.duration, 11)
        XCTAssertEqual(draft.seed, 102)
        let data = try Draft(model: .miniMax).requestData(audioCodes: "1", caption: edit.prompt)
        let request = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(request["caption"] as? String, edit.prompt)
        XCTAssertEqual(request["lyrics"] as? String, "[Instrumental]")
    }

    func testTempoAndTonality() throws {
        let rate = 44100
        var pulse = [Float](repeating: 0, count: rate * 6)
        XCTAssertNil(MusicAnalysis.rhythm(pulse, rate: Double(rate)))
        XCTAssertNil(try MusicAnalysis.tonality(pulse, rate: Double(rate)))
        for index in stride(from: 4410, to: pulse.count, by: rate / 2) {
            pulse[index] = 1
        }
        let tempo = try XCTUnwrap(MusicAnalysis.rhythm(pulse, rate: Double(rate)))
        XCTAssertEqual(tempo.0, 120)
        XCTAssertEqual(tempo.1, 0.1, accuracy: 0.01)
        let analysis = MusicAnalysis(peaks: [], duration: 6, bpm: tempo.0, key: nil, beatOffset: tempo.1)
        XCTAssertEqual(analysis.nearestBeat(2.98), 3.1, accuracy: 0.01)
        let chord = (0..<rate).map { frame -> Float in
            let time = Double(frame) * 2 * Double.pi / Double(rate)
            return Float(sin(261.63 * time) + sin(329.63 * time) + sin(392 * time))
        }
        XCTAssertEqual(try MusicAnalysis.tonality(chord, rate: Double(rate)), "C major")
    }

    func testCrossfadeAndPreservation() async throws {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            try? manager.removeItem(at: folder)
        }
        let source = folder.appending(path: "source.wav")
        let segment = folder.appending(path: "segment.wav")
        let output = folder.appending(path: "mix.wav")
        let original = wav(value: 500, seconds: 3)
        try original.write(to: source)
        try wav(value: -500, seconds: 1).write(to: segment)
        let music = try await MusicAnalysis.analyze(source)
        XCTAssertEqual(music.duration, 3)
        XCTAssertNil(music.key)
        XCTAssertFalse(music.peaks.isEmpty)
        for start in [0, 25] {
            let edit = SectionEdit(range: start..<(start + 25), prompt: "Warm pads", seed: 1, fade: 0.2)
            try await SectionMixer.mix(source: source, segment: segment, edit: edit, output: output)
            let result = try Data(contentsOf: output)
            let lower = 44 + start / 25 * 16000
            let upper = lower + 16000
            XCTAssertEqual(result.prefix(lower), original.prefix(lower))
            XCTAssertEqual(result.dropFirst(upper - 2), original.dropFirst(upper - 2))
            XCTAssertNotEqual(result[lower + 8000], original[lower + 8000])
            let first: Int16 = result.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: lower, as: Int16.self) }
            XCTAssertEqual(first, start == 0 ? -500 : 500)
        }
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    private func codes(_ value: Int, frames: Int) -> String {
        Array(repeating: String(value), count: frames * 8).joined(separator: ",")
    }

}

extension XCTestCase {

    func wav(value: Int16, seconds: Int) -> Data {
        let size = seconds * 16000
        var result = Data("RIFF".utf8)
        result.append(contentsOf: withUnsafeBytes(of: UInt32(36 + size).littleEndian, Array.init))
        result.append(contentsOf: "WAVEfmt ".utf8)
        result.append(contentsOf: [16, 0, 0, 0, 1, 0, 1, 0, 64, 31, 0, 0, 128, 62, 0, 0, 2, 0, 16, 0])
        result.append(contentsOf: "data".utf8)
        result.append(contentsOf: withUnsafeBytes(of: UInt32(size).littleEndian, Array.init))
        let samples = [Int16](repeating: value, count: size / 2)
        samples.withUnsafeBytes { result.append(contentsOf: $0) }
        return result
    }

}
