// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum ScoreParser {

    static func read(_ url: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer {
            try? handle.close()
        }
        guard let data = try handle.read(upToCount: Constants.limit + 1),
              let score = String(data: data, encoding: .utf8), valid(score) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return score
    }

    static func valid(_ score: String) -> Bool {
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
        return body.range(of: #""[A-G][^"]*""#, options: .regularExpression) != nil
            && music.range(of: #"[A-Ga-g]"#, options: .regularExpression) != nil
    }

}

private enum Constants {
    static let limit = 64 * 1024
}
