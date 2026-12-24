// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

// Preserve the RIFF container and every sample outside the selected interval.
enum SectionMixer {

    // Give the player only the selected samples so playback ends at the exact edit boundary.
    static func clip(source: URL, range: Range<Int>) async throws -> Data {
        let data = try Data(contentsOf: source, options: .mappedIfSafe)
        let pcm = try PCM(data)
        guard range.lowerBound >= 0, range.isEmpty == false, range.upperBound <= Draft.durations.upperBound * SectionEdit.rate else {
            throw SectionError.short
        }
        let start = range.lowerBound * pcm.rate / SectionEdit.rate
        let end = range.upperBound * pcm.rate / SectionEdit.rate
        guard end <= pcm.frames else {
            throw SectionError.short
        }
        let header = pcm.offset * 2
        let stride = pcm.channels * 2
        var clip = Data(data.prefix(header))
        clip.append(data[(header + start * stride)..<(header + end * stride)])
        let size = UInt32(clip.count - 8).littleEndian
        let payload = UInt32(clip.count - header).littleEndian
        clip.replaceSubrange(4..<8, with: withUnsafeBytes(of: size, Array.init))
        clip.replaceSubrange((header - 4)..<header, with: withUnsafeBytes(of: payload, Array.init))
        return clip
    }

    static func mix(source: URL, segment: URL, edit: SectionEdit, output: URL) async throws {
        var original = try Data(contentsOf: source)
        let replacement = try Data(contentsOf: segment, options: .mappedIfSafe)
        let target = try PCM(original)
        let insert = try PCM(replacement)
        guard edit.valid, target.rate == insert.rate, target.channels == insert.channels else {
            throw SectionError.audio
        }
        let start = edit.range.lowerBound * target.rate / SectionEdit.rate
        let end = edit.range.upperBound * target.rate / SectionEdit.rate
        let count = end - start
        guard end < target.frames, count <= insert.frames else {
            throw SectionError.short
        }
        let channels = target.channels
        let fade = min(Int(edit.fade * Double(target.rate)), start == 0 ? count : count / 2)
        try original.withUnsafeMutableBytes { (destination: UnsafeMutableRawBufferPointer) in
            try replacement.withUnsafeBytes { (input: UnsafeRawBufferPointer) in
                let samples = destination.bindMemory(to: Int16.self)
                let fresh = input.bindMemory(to: Int16.self)
                let span = min(count, min(target.rate, target.frames - end)) * channels
                let boundary = target.offset + end * channels
                let tail = insert.offset + count * channels
                let before = energy(fresh, start: tail - span, count: span)
                let after = energy(UnsafeBufferPointer(samples), start: boundary, count: span)
                let gain = before > 1 && after > 1 ? min(2, max(0.5, sqrt(after / before))) : 1
                for frame in 0..<count {
                    if frame.isMultiple(of: 8192) {
                        try Task.checkCancellation()
                    }
                    let distance = start == 0 ? count - frame - 1 : min(frame, count - frame - 1)
                    let weight = distance >= fade ? 1 : 0.5 - 0.5 * cos(Double.pi * Double(distance) / Double(fade))
                    for channel in 0..<channels {
                        let index = target.offset + (start + frame) * channels + channel
                        let value = Double(fresh[insert.offset + frame * channels + channel]) * gain
                        let mixed = value * weight + Double(samples[index]) * (1 - weight)
                        samples[index] = Int16(clamping: Int(mixed.rounded()))
                    }
                }
            }
        }
        try original.write(to: output, options: .atomic)
    }

    private static func energy(_ samples: UnsafeBufferPointer<Int16>, start: Int, count: Int) -> Double {
        var sum = 0.0
        for index in start..<(start + count) {
            let value = Double(samples[index])
            sum += value * value
        }
        return sum / Double(count)
    }

}

private struct PCM {
    let rate: Int
    let channels: Int
    let offset: Int
    let frames: Int

    init(_ data: Data) throws {
        guard data.count >= 44, data.starts(with: "RIFF".utf8), data[8..<12].elementsEqual("WAVE".utf8) else {
            throw SectionError.audio
        }
        func number(_ index: Int, bytes: Int) -> Int {
            (0..<bytes).reduce(0) { $0 | (Int(data[index + $1]) << (8 * $1)) }
        }
        var cursor = 12
        var sampleRate = 0
        var channelCount = 0
        while cursor + 8 <= data.count {
            let name = data[cursor..<(cursor + 4)]
            let size = number(cursor + 4, bytes: 4)
            cursor += 8
            guard cursor + size <= data.count else {
                throw SectionError.audio
            }
            if name.elementsEqual("fmt ".utf8), size >= 16,
               number(cursor, bytes: 2) == 1, number(cursor + 14, bytes: 2) == 16 {
                channelCount = number(cursor + 2, bytes: 2)
                sampleRate = number(cursor + 4, bytes: 4)
            }
            if name.elementsEqual("data".utf8), (1...2).contains(channelCount), (8000...192000).contains(sampleRate),
               size.isMultiple(of: channelCount * 2) {
                rate = sampleRate
                channels = channelCount
                offset = cursor / 2
                frames = size / (2 * channelCount)
                return
            }
            cursor += size + size % 2
        }
        throw SectionError.audio
    }
}
