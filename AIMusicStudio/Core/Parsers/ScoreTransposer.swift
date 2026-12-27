// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum ScoreTransposer {

    enum Failure: Error {
        case unsupported
        case missingVocal
    }

    static func apply(_ shift: Transposition, to score: String) throws -> String {
        guard shift.semitones != 0 else {
            return score
        }
        guard Transposition.range.contains(shift.semitones) else {
            throw Failure.unsupported
        }
        var parser = Parser(shift: shift)
        let tokens = try Regex(Constants.tokens)
        let lines = try score.components(separatedBy: "\n").map { line in
            try parser.transform(line, tokens: tokens)
        }
        guard parser.changed else {
            throw shift.target == .vocal ? Failure.missingVocal : Failure.unsupported
        }
        return lines.joined(separator: "\n")
    }

}

private struct Parser {

    let shift: Transposition
    var changed = false
    var voice = ""
    var vocals: Set<String> = ["vocal", "vocals"]
    var initial: Measure?
    var parts: [String: Measure] = [:]

    mutating func transform(_ line: String, tokens: Regex<AnyRegexOutput>) throws -> String {
        let field = line.trimmingCharacters(in: .whitespaces)
        if field.hasPrefix("V:") {
            select(field)
            return line
        }
        if field.hasPrefix("K:") {
            return try key(field)
        }
        guard initial != nil, field.dropFirst().first != ":", field.hasPrefix("%") == false else {
            return line
        }
        var text = ""
        var start = line.startIndex
        for match in line.matches(of: tokens) {
            text += line[start..<match.range.lowerBound]
            text += try replace(String(line[match.range]))
            start = match.range.upperBound
        }
        return text + line[start...]
    }

    mutating func select(_ field: String) {
        let info = field.dropFirst(2).lowercased()
        voice = info.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
        if info.contains("name=\"vocal") || info.contains("snm=\"vocal") {
            vocals.insert(voice)
        }
    }

    mutating func key(_ field: String) throws -> String {
        let value = field.dropFirst(2).trimmingCharacters(in: .whitespacesAndNewlines)
        let name = String(value.prefix { $0.isWhitespace == false && $0 != "%" })
        let measure = try Measure(key: name, shift: shift)
        if initial == nil {
            initial = measure
            voice = ""
        }
        parts[voice] = measure
        return "K:" + measure.destination.name + value.dropFirst(name.count)
    }

    mutating func replace(_ token: String) throws -> String {
        if token.hasPrefix("[V:") {
            select(String(token.dropFirst().dropLast()))
            return token
        }
        if token.hasPrefix("[K:") {
            let field = try key(String(token.dropFirst().dropLast()))
            return "[" + field + "]"
        }
        guard shift.target == .all || vocals.contains(voice), var measure = parts[voice] ?? initial else {
            return token
        }
        if token == "|" {
            measure.reset()
            parts[voice] = measure
            return token
        }
        if token.first == "\"" {
            return shift.target == .all ? measure.chord(token) : token
        }
        guard let first = token.first, Constants.noteStarts.contains(first) else {
            return token
        }
        let result = try measure.note(token)
        changed = true
        parts[voice] = measure
        return result
    }

}

private struct Measure {

    let source: Signature
    let destination: Signature
    let interval: Int
    var input: [Int]
    var output: [Int]

    init(key: String, shift: Transposition) throws {
        interval = shift.semitones
        source = try Signature(key)
        destination = shift.target == .all ? try source.moved(interval) : source
        input = source.offsets
        output = destination.offsets
    }

    mutating func reset() {
        input = source.offsets
        output = destination.offsets
    }

    mutating func note(_ token: String) throws -> String {
        let prefix = token.prefix { "^_=".contains($0) }
        guard let letter = token.dropFirst(prefix.count).first,
              let index = Constants.letters.firstIndex(of: letter.uppercased()) else {
            throw ScoreTransposer.Failure.unsupported
        }
        if prefix.isEmpty == false {
            guard let mark = Constants.marks.firstIndex(of: String(prefix)) else {
                throw ScoreTransposer.Failure.unsupported
            }
            input[index] = mark - 2
        }
        let octave = token.dropFirst(prefix.count + 1).reduce(letter.isLowercase ? 1 : 0) { $0 + ($1 == "," ? -1 : 1) }
        let pitch = Constants.notes[index] + input[index] + octave * 12 + interval
        let (degree, offset) = destination.spelling(pitch)
        let height = (pitch - Constants.notes[degree] - offset) / 12
        let sign = output[degree] == offset ? "" : Constants.marks[offset + 2]
        output[degree] = offset
        let name = Constants.letters[degree]
        if height > 0 {
            return sign + name.lowercased() + String(repeating: "'", count: height - 1)
        }
        return sign + name + String(repeating: ",", count: -height)
    }

    func chord(_ token: String) -> String {
        guard interval % 12 != 0 else {
            return token
        }
        let parts = token.dropFirst().dropLast().split(separator: "/", omittingEmptySubsequences: false)
        let names = parts.map { part -> String in
            guard let first = part.first, let index = Constants.letters.firstIndex(of: String(first)) else {
                return String(part)
            }
            let mark = part.dropFirst().prefix { $0 == "#" || $0 == "b" }
            let pitch = Constants.notes[index] + mark.reduce(0) { $0 + ($1 == "#" ? 1 : -1) } + interval
            let (degree, offset) = destination.spelling(pitch)
            return Constants.letters[degree] + Constants.symbols[offset + 2] + part.dropFirst(mark.count + 1)
        }
        return "\"" + names.joined(separator: "/") + "\""
    }

}

private struct Signature {

    let name: String
    let offsets: [Int]
    let fifths: Int

    init(_ key: String) throws {
        let keys = key.hasSuffix("m") ? Constants.minor : Constants.major
        guard let index = keys.firstIndex(of: key) else {
            throw ScoreTransposer.Failure.unsupported
        }
        name = key
        fifths = index - 7
        var signs = Array(repeating: 0, count: 7)
        let order = fifths < 0 ? Array(Constants.sharps.reversed()) : Constants.sharps
        for degree in order.prefix(abs(fifths)) {
            signs[degree] = fifths.signum()
        }
        offsets = signs
    }

    func moved(_ interval: Int) throws -> Signature {
        guard interval % 12 != 0 else {
            return self
        }
        let keys = name.hasSuffix("m") ? Constants.minor : Constants.major
        // Seven steps around the circle of fifths raise the tonic by one semitone.
        let position = (fifths + interval * 7) % 12
        let normalized = position > 6 ? position - 12 : (position < -5 ? position + 12 : position)
        return try Signature(keys[normalized + 7])
    }

    func spelling(_ pitch: Int) -> (Int, Int) {
        let value = (pitch % 12 + 12) % 12
        for (index, note) in Constants.notes.enumerated() where (note + offsets[index] + 12) % 12 == value {
            return (index, offsets[index])
        }
        if let natural = Constants.notes.firstIndex(of: value) {
            return (natural, 0)
        }
        let offset = fifths < 0 ? -1 : 1
        let index = Constants.notes.firstIndex(of: value - offset) ?? 0
        return (index, offset)
    }

}

private enum Constants {
    static let tokens = #"%.*|"[^"]*"|![^!]*!|\[[A-Za-z]:[^\]]*\]|\||[=_^]*[A-Ga-g][,']*"#
    static let noteStarts = "=_^ABCDEFGabcdefg"
    static let letters = ["C", "D", "E", "F", "G", "A", "B"]
    static let notes = [0, 2, 4, 5, 7, 9, 11]
    static let marks = ["__", "_", "=", "^", "^^"]
    static let symbols = ["bb", "b", "", "#", "##"]
    static let sharps = [3, 0, 4, 1, 5, 2, 6]
    static let major = ["Cb", "Gb", "Db", "Ab", "Eb", "Bb", "F", "C", "G", "D", "A", "E", "B", "F#", "C#"]
    static let minor = ["Abm", "Ebm", "Bbm", "Fm", "Cm", "Gm", "Dm", "Am", "Em", "Bm", "F#m", "C#m", "G#m", "D#m", "A#m"]
}
