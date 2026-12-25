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
