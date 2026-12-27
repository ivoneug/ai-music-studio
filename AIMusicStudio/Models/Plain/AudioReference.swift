// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct ReferenceInfo: Codable, Equatable {

    enum Mode: String, Codable, CaseIterable {
        case melody
        case full
        case continuation

        var composition: Composition {
            switch self {
            case .melody:
                return .melody
            case .full:
                return .auto
            case .continuation:
                return .direct
            }
        }

        var title: String {
            switch self {
            case .melody:
                return Localizations.Studio.melody
            case .full:
                return Localizations.Preserve.full
            case .continuation:
                return Localizations.Reference.continuation
            }
        }

        var hint: String {
            switch self {
            case .melody:
                return Localizations.Reference.melody
            case .full:
                return Localizations.Reference.full
            case .continuation:
                return Localizations.Reference.prefix
            }
        }
    }

    let mode: Mode
    let range: Range<Int>

    var time: String {
        let rate = Double(SectionEdit.rate)
        return String(format: "%.2f – %.2f", Double(range.lowerBound) / rate, Double(range.upperBound) / rate)
    }

    func fits(_ seconds: Int) -> Bool {
        mode != .continuation || range.count < seconds * SectionEdit.rate
    }

}

struct AudioReference {
    let source: ReferenceSource
    let info: ReferenceInfo

    var valid: Bool {
        info.range.lowerBound >= 0 && info.range.count >= SectionEdit.rate && info.range.upperBound <= source.frames
    }
}
