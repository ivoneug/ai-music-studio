// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AVFoundation
import Foundation

enum WaveformParser {

    // MARK: - Static methods
    static func duration(_ url: URL) async throws -> Int {
        let file = try AVAudioFile(forReading: url)
        let seconds = Double(file.length) / file.fileFormat.sampleRate
        guard seconds.isFinite, seconds > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return Int(seconds.rounded())
    }

    static func peaks(url: URL) throws -> [CGFloat] {
        let file = try AVAudioFile(forReading: url)
        guard file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: Constants.chunk) else {
            return []
        }
        var values = [CGFloat](repeating: .zero, count: Constants.count)
        while file.framePosition < file.length {
            try Task.checkCancellation()
            let offset = Int(file.framePosition)
            try file.read(into: buffer, frameCount: Constants.chunk)
            guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else {
                break
            }
            for frame in stride(from: 0, to: Int(buffer.frameLength), by: 8) {
                let index = min(Constants.count - 1, (offset + frame) * Constants.count / Int(file.length))
                for channel in 0..<Int(buffer.format.channelCount) {
                    values[index] = max(values[index], CGFloat(abs(channels[channel][frame])))
                }
            }
        }
        return values
    }

}

private enum Constants {
    static let chunk: AVAudioFrameCount = 8192
    static let count = 128
}
