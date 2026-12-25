// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct YueRequestDTO: Encodable {
    struct Sampling: Encodable {
        let minTokens: Int
    }

    let style: String
    let lyrics: String
    let cot: Composition
    let duration: Int
    let steps: Int
    let seed: UInt32
    let lmSeed: UInt32
    let semanticSampling: Sampling
    let sourceTokens: String?
    let semanticTokens: String?
    let abc: String?
    let outputFormat = "wav16"
}

struct YueReplay: Decodable {
    let seed: UInt32
    let lmSeed: UInt32
    let semanticTokens: String
    let abc: String?
}
