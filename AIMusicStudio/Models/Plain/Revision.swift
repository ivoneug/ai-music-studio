// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct Revision: Identifiable {

    // MARK: - Nested types
    enum Kind: String, Codable {
        case extend
        case remaster
    }

    // MARK: - Properties
    let id = UUID()
    let source: Song
    let kind: Kind
    var duration: Int
    var steps: Int

    // MARK: - Computed properties
    var valid: Bool {
        guard [12, 30, 60].contains(steps) else {
            return false
        }
        switch kind {
        case .extend:
            return source.edit == nil && duration > source.draft.targetDuration && Draft.durations.contains(duration)
        case .remaster:
            return steps > source.draft.steps
        }
    }

    var draft: Draft {
        var result = source.draft
        result.seed = source.draft.resolvedSeed
        result.steps = steps
        if kind == .extend {
            result.duration = duration
        }
        return result
    }

    // MARK: - Init/Deinit
    init(source: Song, kind: Kind) {
        self.source = source
        self.kind = kind
        duration = Draft.presets.first { $0 > source.draft.targetDuration } ?? Draft.durations.upperBound
        steps = kind == .remaster ? (source.draft.steps < 30 ? 30 : 60) : source.draft.steps
    }

}
