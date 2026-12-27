// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct CoverOptions {

    var score = ScoreOptions(preservation: .full)
    var title = String.empty
    var seed = String.empty
    var style = String.empty

    func valid(for song: Song) -> Bool {
        UInt32(seed) != nil && score.preservation == .full && score.valid(for: song)
    }

}

struct ScoreOptions {

    enum Source {
        case audio
        case saved
        case file

        var title: String {
            switch self {
            case .audio:
                return Localizations.Cover.audio
            case .saved:
                return Localizations.Cover.saved
            case .file:
                return Localizations.Cover.file
            }
        }
    }

    var preservation: Preservation = .off
    var source = Source.audio
    var shift = Transposition()
    var notation: String?
    var filename: String?

    var transcribes: Bool {
        preservation != .off && source == .audio
    }

    func valid(for song: Song) -> Bool {
        guard let mode = preservation.mode else {
            return true
        }
        switch source {
        case .audio:
            return true
        case .saved:
            return song.hasScore(for: mode)
        case .file:
            guard let notation else {
                return false
            }
            return ScoreParser.valid(notation) || (mode == .melody && ScoreParser.valid(notation, mode: .melody))
        }
    }

}
