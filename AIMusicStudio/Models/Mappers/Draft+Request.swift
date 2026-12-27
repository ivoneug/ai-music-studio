// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

extension Draft {

    func requestData(
        audioCodes: String? = nil,
        caption: String? = nil,
        operation: Revision.Kind? = nil,
        score: String? = nil
    ) throws -> Data {
        if engine == .yue {
            return try yueRequest(codes: audioCodes, operation: operation, score: score)
        }
        guard operation != .rerender, operation != .cover else {
            throw CocoaError(.fileReadCorruptFile)
        }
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

private extension Draft {

    func yueRequest(codes: String?, operation: Revision.Kind?, score: String?) throws -> Data {
        if operation == .cover {
            guard mode == .auto, codes == nil, let score, ScoreParser.valid(score) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        } else if (codes == nil) != (operation == nil) || codes?.isEmpty == true {
            throw CocoaError(.fileReadCorruptFile)
        }
        let request = YueRequestDTO(
            style: style,
            lyrics: instrumental ? "[Instrumental]" : lyrics,
            cot: mode,
            duration: targetDuration,
            steps: steps,
            seed: renderSeed,
            lmSeed: resolvedSeed,
            semanticSampling: .init(minTokens: duration == 0 ? 200 : targetDuration * 25),
            sourceTokens: operation == .extend ? codes : nil,
            semanticTokens: operation == .extend ? nil : codes,
            abc: score
        )
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try encoder.encode(request)
    }

}
