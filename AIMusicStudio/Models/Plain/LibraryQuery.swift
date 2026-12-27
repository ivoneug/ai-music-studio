// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct LibraryQuery: Equatable {

    enum Kind: CaseIterable {
        case reference
        case generation
        case copy
        case cover
        case extend
        case remaster
        case rerender
        case reinterpret

        var title: String {
            switch self {
            case .reference:
                return Localizations.Reference.title
            case .generation:
                return Localizations.Library.generation
            case .copy:
                return Localizations.Library.copy
            case .cover:
                return Localizations.Cover.title
            case .extend:
                return Localizations.Library.extensionType
            case .remaster:
                return Localizations.Studio.remaster
            case .rerender:
                return Localizations.Studio.rerender
            case .reinterpret:
                return Localizations.Edit.title
            }
        }

        init(_ song: Song) {
            if song.reference != nil {
                self = .reference
                return
            }
            if song.edit != nil {
                self = .reinterpret
                return
            }
            switch song.operation {
            case .cover:
                self = .cover
            case .extend:
                self = .extend
            case .remaster:
                self = .remaster
            case .rerender:
                self = .rerender
            case nil:
                self = song.sourceID == nil ? .generation : .copy
            }
        }
    }

    var text = String.empty
    var engine: MusicModel?
    var quality: Int?
    var kind: Kind?

    var filtered: Bool {
        engine != nil || quality != nil || kind != nil
    }

    var active: Bool {
        filtered || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    func results(in songs: [Song]) -> [Song] {
        let terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
        return songs.filter { song in
            if let engine, song.draft.engine != engine {
                return false
            }
            if let quality, song.draft.qualitySteps != quality {
                return false
            }
            if let kind, Kind(song) != kind {
                return false
            }
            let fields = [song.title, song.draft.style, song.draft.lyrics, song.edit?.prompt, song.note].compactMap { $0 }
            return terms.allSatisfy { term in
                fields.contains { $0.localizedStandardContains(term) }
            }
        }
    }

}

extension Draft {

    var qualitySteps: Int {
        switch steps {
        case 12, 60:
            return steps
        default:
            return 30
        }
    }

}

struct TrackComparison: Equatable {
    let first: UUID
    let second: UUID

    func contains(_ id: UUID) -> Bool {
        id == first || id == second
    }
}
