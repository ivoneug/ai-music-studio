// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct CoverOptions {

    enum Source {
        case audio
        case saved
        case file
    }

    var source = Source.audio
    var seed = String.empty
    var style = String.empty
    var notation: String?
    var filename: String?

    func valid(for song: Song) -> Bool {
        guard UInt32(seed) != nil else {
            return false
        }
        switch source {
        case .audio:
            return true
        case .saved:
            return song.draft.engine == .yue && song.draft.mode == .auto
        case .file:
            return notation.map(ScoreParser.valid) == true
        }
    }

}
