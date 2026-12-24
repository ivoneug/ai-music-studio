// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

extension Draft {

    func requestData() throws -> Data {
        let request = RequestDTO(
            caption: instrumental ? "\(style), instrumental, no vocals" : style,
            lyrics: instrumental ? "[Instrumental]" : lyrics,
            duration: targetDuration,
            steps: steps
        )
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try encoder.encode(request)
    }

}
