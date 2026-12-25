// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

@testable import AIMusicStudio
import XCTest

final class StudioTests: XCTestCase {

    func testProgressRejectsDiagnosticsAndInvalidCounters() {
        XCTAssertNil(ProgressParser.parse("[AR] 0 frames"))
        XCTAssertNil(ProgressParser.parse("[Studio] render 2 1 32"))
        XCTAssertNil(ProgressParser.parse("[Studio] compose 0 0 32"))
        XCTAssertNil(ProgressParser.parse("[Studio] decode 0 1 -12"))
    }

    func testEstimatesAreScopedToOnePhase() throws {
        let start = try XCTUnwrap(ProgressParser.parse("[Studio] compose 10 100 2000"))
        let next = try XCTUnwrap(ProgressParser.parse("[Studio] compose 30 100 2020"))
        let render = try XCTUnwrap(ProgressParser.parse("[Studio] render 50 100 2048"))
        XCTAssertEqual(next.remaining(since: start, elapsed: 10), 35)
        XCTAssertNil(render.remaining(since: next, elapsed: 10))
        XCTAssertNil(next.remaining(since: next, elapsed: 10))
    }

    func testRequest() throws {
        var draft = Draft()
        XCTAssertFalse(draft.isValid)
        draft.style = "piano"
        draft.lyrics = "hidden"
        let request = try XCTUnwrap(JSONSerialization.jsonObject(with: draft.requestData()) as? [String: Any])
        XCTAssertEqual(request["cot"] as? String, "full")
        XCTAssertEqual(request["lyrics"] as? String, "[Instrumental]")
        XCTAssertEqual(request["output_format"] as? String, "wav16")
        XCTAssertEqual(request["duration"] as? Int, 15)
        XCTAssertEqual(request["steps"] as? Int, 30)
        draft.instrumental = false
        draft.lyrics = "  \n"
        XCTAssertFalse(draft.isValid)
        draft.lyrics = "[Verse]\nНочь"
        XCTAssertTrue(draft.isValid)
        let vocal = try XCTUnwrap(JSONSerialization.jsonObject(with: draft.requestData()) as? [String: Any])
        XCTAssertEqual(vocal["lyrics"] as? String, draft.lyrics)
    }

    func testDurationLimitsAndContext() throws {
        var draft = Draft(model: .miniMax)
        draft.style = "piano"
        for value in [4, 15, 127, 240, 299, 300, 0] {
            draft.duration = value
            XCTAssertTrue(draft.isValid)
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: draft.requestData()) as? [String: Any])
            XCTAssertEqual(json["duration"] as? Int, value == 0 ? 300 : value)
        }
        draft.instrumental = false
        draft.lyrics = String(repeating: "la ", count: 1700)
        XCTAssertGreaterThan(try XCTUnwrap(Int(draft.context)), 7500 + 5000)
        for value in [-1, 1, 301] {
            draft.duration = value
            XCTAssertFalse(draft.isValid)
        }
    }

    func testBundledEngine() {
        let path = Bundle.main.bundleURL.appending(path: "Contents/Helpers/mm-synth").path
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: path))
        XCTAssertNotNil(Bundle.main.url(forResource: "Models", withExtension: "tsv"))
    }

    func testProcessStream() async {
        let command = Command(executable: URL(fileURLWithPath: "/usr/bin/printf"), arguments: ["first\\nsecond"])
        let (stream, _) = ProcessService().stream(command)
        var lines: [String] = []
        var exits: [Int32] = []
        for await event in stream {
            switch event {
            case .lines(let values):
                lines.append(contentsOf: values)
            case .exit(let code):
                exits.append(code)
            }
        }
        XCTAssertEqual(lines, ["first", "second"])
        XCTAssertEqual(exits, [0])
    }

    @MainActor
    func testDependencyGraph() {
        let provider = ProviderLocator.resolve(StudioProviderProtocol.self)
        XCTAssertFalse(provider.state.busy)
        XCTAssertTrue(provider === ProviderLocator.resolve(StudioProviderProtocol.self))
    }

}
