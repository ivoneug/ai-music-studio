// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct RenderProgress: Equatable {

    enum Phase: String {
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

    static func parse(_ line: String) -> RenderProgress? {
        let parts = line.split(separator: " ")
        guard parts.count == 5, parts[0] == "[Studio]",
              let phase = RenderProgress.Phase(rawValue: String(parts[1])),
              let completed = Int(parts[2]), let total = Int(parts[3]),
              let memory = Int64(parts[4]), memory >= 0, total > 0, (0...total).contains(completed) else {
            return nil
        }
        return RenderProgress(phase: phase, completed: completed, total: total, memory: memory)
    }

}
