// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AVFoundation
import Foundation

final class ReferenceSource: Identifiable {

    let name: String
    let audio: URL
    let music: MusicAnalysis

    var frames: Int {
        Int((music.duration * Double(SectionEdit.rate)).rounded(.down))
    }

    private init(name: String, audio: URL, music: MusicAnalysis) {
        self.name = name
        self.audio = audio
        self.music = music
    }

    deinit {
        try? FileManager.default.removeItem(at: audio)
    }

    static func read(_ url: URL) async throws -> ReferenceSource {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
        do {
            try autoreleasepool { try convert(url, to: file) }
            try Task.checkCancellation()
            let music = try await MusicAnalysis.analyze(file)
            return ReferenceSource(name: url.lastPathComponent, audio: file, music: music)
        } catch {
            try? FileManager.default.removeItem(at: file)
            if error is SectionError || (error as NSError).domain == NSOSStatusErrorDomain {
                throw ReferenceError.unsupported
            }
            throw error
        }
    }

    private static func convert(_ url: URL, to output: URL) throws {
        let input = try AVAudioFile(forReading: url)
        let format = input.processingFormat
        guard (1...2).contains(format.channelCount), (8000...192000).contains(format.sampleRate),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: Constants.chunk) else {
            throw ReferenceError.unsupported
        }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVNumberOfChannelsKey: Int(format.channelCount),
            AVSampleRateKey: format.sampleRate,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]
        let target = try AVAudioFile(forWriting: output, settings: settings)
        let limit = AVAudioFramePosition(format.sampleRate * Double(Draft.durations.upperBound))
        let length = input.length
        while input.framePosition < length {
            try Task.checkCancellation()
            let count = min(Constants.chunk, AVAudioFrameCount(clamping: length - input.framePosition))
            try input.read(into: buffer, frameCount: count)
            if buffer.frameLength == 0 {
                break
            }
            guard target.framePosition + AVAudioFramePosition(buffer.frameLength) <= limit else {
                throw ReferenceError.tooLong
            }
            try target.write(from: buffer)
        }
    }

}

enum ReferenceError: LocalizedError {
    case tooLong
    case invalid
    case unsupported

    var errorDescription: String? {
        switch self {
        case .tooLong:
            return Localizations.Reference.limit
        case .unsupported:
            return Localizations.Reference.unsupported
        case .invalid:
            return Localizations.Reference.invalid
        }
    }
}

private enum Constants {
    static let chunk: AVAudioFrameCount = 8192
}
