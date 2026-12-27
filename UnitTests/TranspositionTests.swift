// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import Combine
import XCTest

final class TranspositionTests: XCTestCase {

    private let song = """
    X:1
    V: Vocal name="Vocal Melody"
    V: Ins name="Guitar"
    K:G
    V: Vocal
    "G/B"B,D2F|"Em"GABd|
    V: Ins
    G,2A,B,|D2z2|
    """

    func testWholeSong() throws {
        XCTAssertEqual(try ScoreTransposer.apply(Transposition(), to: song), song)
        let five = try ScoreTransposer.apply(Transposition(semitones: 5), to: song)
        XCTAssertTrue(five.contains("K:C\nV: Vocal\n\"C/E\"EG2B|\"Am\"cdeg|"))
        XCTAssertTrue(five.hasSuffix("C2DE|G2z2|"))
        let seven = try ScoreTransposer.apply(Transposition(semitones: 7), to: song)
        XCTAssertTrue(seven.contains("K:D\nV: Vocal\n\"D/F#\"FA2c|\"Bm\"defa|"))
        XCTAssertEqual(try ScoreTransposer.apply(Transposition(semitones: -7), to: seven), song)
    }

    func testVocalOnly() throws {
        let octave = Transposition(semitones: 12, target: .vocal)
        let result = try ScoreTransposer.apply(octave, to: song)
        XCTAssertEqual(result, song.replacingOccurrences(of: "B,D2F|", with: "Bd2f|").replacingOccurrences(of: "GABd|", with: "gabd'|"))
        let lower = try ScoreTransposer.apply(Transposition(semitones: -1, target: .vocal), to: "K:G\nV: Vocal\nFFG|F|")
        XCTAssertEqual(lower, "K:G\nV: Vocal\n=FF^F|=F|")
        XCTAssertThrowsError(try ScoreTransposer.apply(octave, to: "K:C\nV: Vocal\nZ2|\nV: Ins\nCDEF|"))
    }

    func testKeyChangesAndAccidentals() throws {
        let score = "K:Am\n[V:Vocal]\"Am7/E\"A2^GG|[K:C]G2=FF| % ABC"
        let result = try ScoreTransposer.apply(Transposition(semitones: 2), to: score)
        XCTAssertEqual(result, "K:Bm\n[V:Vocal]\"Bm7/F#\"B2^AA|[K:D]A2GG| % ABC")
        XCTAssertThrowsError(try ScoreTransposer.apply(Transposition(semitones: 3), to: "K:none\nABC|"))
    }

    @MainActor
    func testCopyAndSwitchingOffClearShift() {
        let provider = StudioProvider(
            process: ProcessService(),
            models: OfflineModels(),
            player: PlayerService(),
            library: LibraryRepository()
        )
        let model = StudioViewModel(provider: provider, navigation: CurrentValueSubject(nil))
        let source = Song(id: UUID(), date: Date(), title: "Test", draft: Draft(style: "Pop", instrumental: false))
        model.reuse(source)
        model.preserve(.full)
        model.transpose(Transposition(semitones: 7))
        XCTAssertEqual(model.shift.semitones, 7)
        model.preserve(.off)
        XCTAssertEqual(model.shift, Transposition())
        model.preserve(.melody)
        model.transpose(Transposition(semitones: 12, target: .vocal))
        model.reuse(source)
        XCTAssertEqual(model.shift, Transposition())
    }

}
