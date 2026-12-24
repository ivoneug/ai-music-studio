// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

extension Draft {

    func requestData(audioCodes: String? = nil, caption: String? = nil) throws -> Data {
        let request = RequestDTO(
            caption: caption ?? (instrumental ? "\(style), instrumental, no vocals" : style),
            lyrics: instrumental ? "[Instrumental]" : lyrics,
            duration: targetDuration,
            steps: steps,
            seed: resolvedSeed,
            lmSeed: resolvedSeed,
            audioCodes: audioCodes
        )
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try encoder.encode(request)
    }

}
