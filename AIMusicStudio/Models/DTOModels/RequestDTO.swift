// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct RequestDTO: Encodable {
    let caption: String
    let lyrics: String
    let duration: Int
    let steps: Int
    let seed: UInt32
    let lmSeed: UInt32
    let audioCodes: String?
    let outputFormat = "wav16"
}
