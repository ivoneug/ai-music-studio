// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct SectionEdit: Codable, Equatable {
    let range: Range<Int>
    let prompt: String
    let seed: UInt32
    var fade: Double

    // MiniMax represents one second as 25 frames of eight codes each.
    static let rate = 25

    static let defaultFade = 0.08

    var valid: Bool {
        range.lowerBound >= 0 && range.upperBound <= Draft.durations.upperBound * Self.rate
            && range.count >= Self.rate && (0...Double(range.count) / Double(Self.rate)).contains(fade)
            && prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    func draft(for source: Song) -> Draft {
        var result = source.draft
        result.style = prompt
        result.duration = max(4, (range.count + Self.rate - 1) / Self.rate)
        result.seed = seed
        return result
    }
}

struct SectionTake: Identifiable {
    let id = UUID()
    let source: Song
    let edit: SectionEdit
    let folder: URL

    var segment: URL {
        folder.appending(path: "segment.wav")
    }

    var preview: URL {
        folder.appending(path: "preview.wav")
    }
}

enum SectionError: LocalizedError {
    case short
    case audio
    case codes

    var errorDescription: String? {
        switch self {
        case .short:
            return Localizations.Edit.short
        case .audio:
            return Localizations.Edit.audio
        case .codes:
            return Localizations.Error.replay
        }
    }
}

struct SectionSelection {
    var range = 0..<125
    var adjustingStart = false

    mutating func restore(_ value: Range<Int>, limit: Int) {
        let start = min(max(0, value.lowerBound), limit - SectionEdit.rate)
        range = start..<min(limit, max(start + SectionEdit.rate, value.upperBound))
        adjustingStart = false
    }

    mutating func move(to frame: Int, limit: Int) {
        if adjustingStart {
            range = max(0, min(frame, range.upperBound - SectionEdit.rate))..<range.upperBound
        } else {
            range = range.lowerBound..<min(limit, max(frame, range.lowerBound + SectionEdit.rate))
        }
    }

    mutating func relocate(start: Int, limit: Int) {
        let lower = min(max(0, start), limit - range.count)
        range = lower..<(lower + range.count)
    }

    mutating func snap(_ music: MusicAnalysis) {
        let rate = Double(SectionEdit.rate)
        let frame = adjustingStart ? range.lowerBound : range.upperBound
        move(to: Int((music.nearestBeat(Double(frame) / rate) * rate).rounded()), limit: music.lastFrame)
    }
}
