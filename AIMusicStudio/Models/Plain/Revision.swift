// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct Revision: Identifiable {

    // MARK: - Nested types
    enum Kind: String, Codable {
        case extend
        case remaster
        case rerender
        case cover
    }

    // MARK: - Properties
    let id = UUID()
    let source: Song
    let kind: Kind
    var duration: Int
    var steps: Int
    var acousticSeed = String.empty
    var cover = CoverOptions()

    // MARK: - Computed properties
    var valid: Bool {
        guard [12, 30, 60].contains(steps) else {
            return false
        }
        switch kind {
        case .cover:
            return Draft.durations.contains(duration) && cover.valid(for: source) && draft.isValid
        case .extend:
            return source.edit == nil && duration > source.length && Draft.durations.contains(duration)
        case .remaster:
            return steps > source.draft.steps
        case .rerender:
            guard let seed = UInt32(acousticSeed) else {
                return false
            }
            return source.draft.engine == .yue && source.edit == nil && steps == source.draft.steps && seed != source.draft.renderSeed
        }
    }

    var draft: Draft {
        var result = source.draft
        result.seed = source.draft.resolvedSeed
        result.steps = steps
        if kind == .cover {
            result.model = .yue
            result.mode = .auto
            result.duration = duration
            result.style = cover.style
            result.seed = UInt32(cover.seed)
            result.acousticSeed = nil
            let title = cover.title.trimmingCharacters(in: .whitespacesAndNewlines)
            result.title = title.isEmpty ? source.title : title
        }
        if kind == .rerender {
            result.acousticSeed = UInt32(acousticSeed)
        }
        if kind == .extend {
            result.duration = duration
        }
        return result
    }

    // MARK: - Init/Deinit
    init(source: Song, kind: Kind) {
        self.source = source
        self.kind = kind
        duration = Draft.presets.first { $0 > source.length } ?? Draft.durations.upperBound
        steps = kind == .remaster ? (source.draft.steps < 30 ? 30 : 60) : source.draft.steps
        if kind == .cover {
            duration = max(Draft.durations.lowerBound, min(source.length, Draft.durations.upperBound))
            cover.title = source.title
            cover.style = source.draft.style
            cover.seed = String(source.draft.resolvedSeed)
        }
        if kind == .rerender {
            rollAcousticSeed()
        }
    }

    mutating func rollAcousticSeed() {
        let previous = UInt32(acousticSeed)
        var value: UInt32
        repeat {
            value = UInt32.random(in: .min ... .max)
        } while value == previous || value == source.draft.renderSeed
        acousticSeed = String(value)
    }

}
