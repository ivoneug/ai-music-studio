// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct SectionCodes {

    // MARK: - Nested types
    struct Result {
        let full: String
        let window: String
        let duration: Int
    }

    // MARK: - Properties
    private let source: [Substring]
    private let indices: Range<Int>

    // MARK: - Computed properties
    var reference: String {
        source[indices].joined(separator: ",")
    }

    // MARK: - Init/Deinit
    init(original: String, range: Range<Int>) throws {
        source = try Self.parse(original)
        guard range.lowerBound >= 0, range.isEmpty == false, range.upperBound < source.count / Constants.width else {
            throw SectionError.codes
        }
        // The first row supplies LM feedback. Each following row produces one audio frame.
        indices = (range.lowerBound * Constants.width)..<((range.upperBound + 1) * Constants.width)
    }

    // MARK: - Internal methods
    func replacing(with generated: String) throws -> Result {
        var insert = try Self.parse(generated)
        guard insert.count == indices.count else {
            throw SectionError.codes
        }
        for index in stride(from: 0, to: insert.count, by: Constants.width) {
            guard insert[index] == source[indices.lowerBound + index] else {
                throw SectionError.codes
            }
        }

        // An interior window shares its feedback row with the preceding unedited frame.
        if indices.lowerBound > 0 {
            let start = indices.lowerBound
            insert.replaceSubrange(0..<Constants.width, with: source[start..<(start + Constants.width)])
        }

        // Include a full synthesis hop after the cut and align to the engine's four-second grid.
        let frames = insert.count / Constants.width - 1
        let hop = Constants.hop
        let windowFrames = ((frames + hop - 1) / hop + 1) * hop
        let end = min(source.count, indices.lowerBound + (windowFrames + 1) * Constants.width)
        let context = source[indices.upperBound..<end]
        let window = insert + context
        let duration = (window.count / Constants.width - 1 + SectionEdit.rate - 1) / SectionEdit.rate
        return Result(
            full: (source[..<indices.lowerBound] + insert + source[indices.upperBound...]).joined(separator: ","),
            window: window.joined(separator: ","),
            duration: duration
        )
    }

    // MARK: - Private methods
    private static func parse(_ codes: String) throws -> [Substring] {
        let values = codes.split(separator: ",", omittingEmptySubsequences: false)
        guard values.count.isMultiple(of: Constants.width) else {
            throw SectionError.codes
        }
        for (index, value) in values.enumerated() {
            let limit = index.isMultiple(of: Constants.width) ? Constants.semanticCount : Constants.acousticCount
            guard let token = UInt16(value), token < limit else {
                throw SectionError.codes
            }
        }
        return values
    }

}

private enum Constants {
    static let width = 8
    static let hop = 4 * SectionEdit.rate
    static let semanticCount: UInt16 = 16384
    static let acousticCount: UInt16 = 1024
}
