// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

enum MusicModel: String, Codable, CaseIterable {
    case yue
    case miniMax

    static let defaultModel = MusicModel.yue

    var title: String {
        self == .yue ? "YuE2" : "MiniMax Music 3"
    }

    var fileCount: Int {
        self == .yue ? 2 : 5
    }

    var installTitle: String {
        self == .yue ? Localizations.Studio.installYue : Localizations.Studio.install
    }

    var details: String {
        self == .yue ? "YuE2 · 3B Q8_0" : "MiniMax Music 3 · Q5_K_M"
    }

    var modelURL: URL? {
        if self == .yue {
            return URL(string: "https://huggingface.co/Serveurperso/YuE2-GGUF")
        }
        return URL(string: "https://huggingface.co/MiniMaxAI/MiniMax-Music3/blob/main/LICENSE")
    }
}

enum Composition: String, Codable, CaseIterable {
    case auto = "full"
    case melody
    case direct = "off"

    var explanation: String {
        switch self {
        case .auto:
            return Localizations.Studio.autoHelp
        case .melody:
            return Localizations.Studio.melodyHelp
        case .direct:
            return Localizations.Studio.directHelp
        }
    }

    var title: String {
        switch self {
        case .auto:
            return Localizations.Studio.autoScore
        case .melody:
            return Localizations.Studio.melody
        case .direct:
            return Localizations.Studio.direct
        }
    }
}

enum Preservation: CaseIterable {
    case off
    case melody
    case full

    var mode: Composition? {
        switch self {
        case .off:
            return nil
        case .melody:
            return .melody
        case .full:
            return .auto
        }
    }

    var title: String {
        switch self {
        case .off:
            return Localizations.Preserve.off
        case .melody:
            return Localizations.Studio.melody
        case .full:
            return Localizations.Preserve.full
        }
    }

    var explanation: String {
        switch self {
        case .off:
            return Localizations.Preserve.offHelp
        case .melody:
            return Localizations.Preserve.melodyHelp
        case .full:
            return Localizations.Preserve.fullHelp
        }
    }
}

extension Song {

    func hasScore(for mode: Composition) -> Bool {
        draft.engine == .yue && (draft.mode == .auto || (draft.mode == .melody && mode == .melody))
    }

}
