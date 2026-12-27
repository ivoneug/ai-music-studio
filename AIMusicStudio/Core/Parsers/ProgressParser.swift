// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct RenderProgress: Equatable {

    enum Phase: String {
        case transcribe
        case score
        case compose
        case render
        case decode
    }

    let phase: Phase
    let completed: Int
    let total: Int
    let memory: Int64

    func remaining(since sample: RenderProgress, elapsed: TimeInterval) -> Int? {
        guard phase == sample.phase, total == sample.total, completed > sample.completed, completed < total, elapsed > 0 else {
            return nil
        }
        return Int(ceil(elapsed * Double(total - completed) / Double(completed - sample.completed)))
    }

}

enum ProgressParser {

    private static func yue(_ parts: [Substring]) -> RenderProgress? {
        guard parts.count >= 3 else {
            return nil
        }
        let phase: RenderProgress.Phase
        switch (parts[0], parts[1]) {
        case ("[SheetSage]", "Decoding"):
            phase = .transcribe
        case ("[AR]", "Score"):
            phase = .score
        case ("[AR]", "Semantic"):
            phase = .compose
        case ("[NAR]", "Step"):
            phase = .render
        case ("[VAE]", "Track"):
            phase = .decode
        default:
            return nil
        }
        let pair = parts[2].prefix { $0.isNumber || $0 == "/" }.split(separator: "/")
        guard pair.count == 2, let current = Int(pair[0]), let total = Int(pair[1]),
              total > 0, (0...total).contains(current) else {
            return nil
        }
        return RenderProgress(phase: phase, completed: current, total: total, memory: 0)
    }

    static func parse(_ line: String) -> RenderProgress? {
        let parts = line.split(separator: " ")
        if parts.first != "[Studio]" {
            return yue(parts)
        }
        guard parts.count == 5, parts[0] == "[Studio]",
              let phase = RenderProgress.Phase(rawValue: String(parts[1])),
              let completed = Int(parts[2]), let total = Int(parts[3]),
              let memory = Int64(parts[4]), memory >= 0, total > 0, (0...total).contains(completed) else {
            return nil
        }
        return RenderProgress(phase: phase, completed: completed, total: total, memory: memory)
    }

}
