// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct Song: Codable, Identifiable, Equatable {

    // MARK: - Properties
    let id: UUID
    let date: Date
    private(set) var title: String
    private(set) var draft: Draft
    var favorite = false
    var sourceID: UUID?
    var operation: Revision.Kind?
    var edit: SectionEdit?
    var semanticFrames: Int?
    var note: String?
    var reference: ReferenceInfo?

    mutating func rename(to name: String) {
        title = name
        draft.title = name
    }

    var length: Int {
        guard let semanticFrames, draft.engine == .yue else {
            return draft.targetDuration
        }
        return (semanticFrames + 24) / 25
    }

    var replay: URL {
        audio.deletingPathExtension().appendingPathExtension("json")
    }

    // MARK: - Computed properties
    var audio: URL {
        StudioPaths.library.appending(path: id.uuidString).appending(path: "track.wav")
    }

}

struct Draft: Codable, Equatable {

    // MARK: - Static properties
    static let durations = 4...300
    static let presets = [15, 30, 60, 120, 180, 240, durations.upperBound]

    // MARK: - Properties
    var title = String.empty
    var style = String.empty
    var lyrics = String.empty
    var instrumental = true
    var duration = 15
    var steps = 30
    var seed: UInt32?
    var acousticSeed: UInt32?
    var model: MusicModel? = .defaultModel
    var composition: Composition?

    var engine: MusicModel {
        // Songs saved before the model selector only used MiniMax.
        model ?? .miniMax
    }

    var mode: Composition {
        get {
            composition ?? .auto
        }
        set {
            composition = newValue
        }
    }

    var renderSeed: UInt32 {
        acousticSeed ?? resolvedSeed
    }

    // Versions before seed controls used the CLI default for both generators.
    var resolvedSeed: UInt32 {
        seed ?? 42
    }

    // MARK: - Computed properties
    var isValid: Bool {
        (duration == 0 || Self.durations.contains(duration))
            && style.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            && (instrumental || lyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
    }

    var targetDuration: Int {
        duration == 0 ? Self.durations.upperBound : duration
    }

    var context: String {
        if engine == .yue {
            return targetDuration <= 60 ? "8192" : "24576"
        }
        let promptBytes = style.utf8.count + (instrumental ? 0 : lyrics.utf8.count)
        let frames = targetDuration * Constants.framesPerSecond
        let capacity = frames + min(promptBytes + Constants.promptOverhead, Constants.promptBudget)
        return String(Constants.contextSizes.first { $0 >= capacity } ?? Constants.maximumContext)
    }

    var displayTitle: String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? String(style.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48)) : name
    }

}

enum StudioPaths {
    static let base = URL.applicationSupportDirectory.appending(path: "AIMusicStudio")
    static let library = AppInfo.isRunningTests
        ? FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        : base.appending(path: "Library")
    static let models = base.appending(path: "Models")
}

private enum Constants {
    static let framesPerSecond = 25
    static let promptOverhead = 512
    static let promptBudget = 5001
    static let contextSizes = [4096, 8192, 10240]
    static let maximumContext = 12544
}
