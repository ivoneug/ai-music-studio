// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum ScoreParser {

    static func read(_ url: URL, mode: Composition? = .auto) async throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer {
            try? handle.close()
        }
        guard let data = try handle.read(upToCount: Constants.limit + 1),
              let score = String(data: data, encoding: .utf8),
              valid(score, mode: mode ?? .auto) || (mode == nil && valid(score, mode: .melody)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return score
    }

    static func melody(_ score: String) -> String {
        score.components(separatedBy: "\n").map { line in
            guard line.trimmingCharacters(in: .whitespaces).dropFirst().first != ":" else {
                return line
            }
            return line.replacingOccurrences(of: #""(?:[A-G]|N\.C\.)[^"]*""#, with: "", options: .regularExpression)
        }.joined(separator: "\n")
    }

    static func valid(_ score: String, mode: Composition = .auto) -> Bool {
        guard score.utf8.count <= Constants.limit, score.contains("\0") == false else {
            return false
        }
        let lines = score.components(separatedBy: .newlines).map {
            $0.prefix { $0 != "%" }.trimmingCharacters(in: .whitespaces)
        }
        guard let key = lines.firstIndex(where: { $0.hasPrefix("K:") }) else {
            return false
        }
        let body = lines.dropFirst(key + 1).filter { $0.dropFirst().first != ":" }.joined(separator: "\n")
        let music = body.replacingOccurrences(of: #""[^"]*"|![^!]*!|\[[A-Za-z]:[^\]]*\]"#, with: "", options: .regularExpression)
        let chords = body.range(of: #""[A-G][^"]*""#, options: .regularExpression) != nil
        return mode != .direct && chords == (mode == .auto) && music.range(of: #"[A-Ga-g]"#, options: .regularExpression) != nil
    }

}

private enum Constants {
    static let limit = 64 * 1024
}
