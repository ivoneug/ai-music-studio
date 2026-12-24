// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Accelerate
import AVFoundation
import Foundation

struct MusicAnalysis {
    let peaks: [CGFloat]
    let duration: Double
    let bpm: Int?
    let key: String?
    let beatOffset: Double

    var lastFrame: Int {
        min(SectionEdit.rate * Draft.durations.upperBound, Int(duration * Double(SectionEdit.rate)) - 1)
    }

    var description: String {
        [bpm.map { "\($0) BPM" }, key].compactMap { $0 }.joined(separator: ", ")
    }

    func nearestBeat(_ seconds: Double) -> Double {
        guard let bpm else {
            return seconds
        }
        let period = 60 / Double(bpm)
        return beatOffset + ((seconds - beatOffset) / period).rounded() * period
    }

    static func analyze(_ url: URL) async throws -> MusicAnalysis {
        let file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        let duration = Double(file.length) / rate
        guard duration >= 1.08 else {
            throw SectionError.short
        }
        let count = AVAudioFrameCount(min(file.length, Int64(rate * 45)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count) else {
            throw SectionError.audio
        }
        try file.read(into: buffer, frameCount: count)
        guard let samples = buffer.floatChannelData, buffer.frameLength == count else {
            throw SectionError.audio
        }
        let mono = Array(UnsafeBufferPointer(start: samples[0], count: Int(count)))
        let tempo = rhythm(mono, rate: rate)
        let key = try tonality(mono, rate: rate)
        return MusicAnalysis(
            peaks: try WaveformParser.peaks(url: url),
            duration: duration,
            bpm: tempo?.0,
            key: key,
            beatOffset: tempo?.1 ?? 0
        )
    }

    // Autocorrelation of positive changes in energy, sampled at 100 Hz.
    static func rhythm(_ samples: [Float], rate: Double) -> (Int, Double)? {
        let hop = Int(rate / 100)
        guard hop > 0, samples.count > hop * 200 else {
            return nil
        }
        var onset: [Float] = []
        var previous: Float = 0
        for start in stride(from: 0, through: samples.count - hop, by: hop) {
            let energy = vDSP.rootMeanSquare(samples[start..<(start + hop)])
            onset.append(max(0, energy - previous))
            previous = energy
        }
        let power = vDSP.dot(onset, onset)
        guard power > 0 else {
            return nil
        }
        var best = power * 0.12
        var lag = 0
        for offset in 32...92 {
            let score = vDSP.dot(onset.dropFirst(offset), onset.dropLast(offset))
            if score > best {
                best = score
                lag = offset
            }
        }
        guard lag > 0 else {
            return nil
        }
        var phase = [Float](repeating: 0, count: lag)
        for (index, value) in onset.enumerated() {
            phase[index % lag] += value
        }
        let peak = phase.indices.max { phase[$0] < phase[$1] } ?? 0
        return (Int((6000 / Double(lag)).rounded()), Double(peak) / 100)
    }

    // Fold spectral peaks into pitch classes and compare with major/minor key profiles.
    static func tonality(_ samples: [Float], rate: Double) throws -> String? {
        let size = 16384
        guard samples.count >= size, let fft = vDSP.FFT(log2n: 14, radix: .radix2, ofType: DSPSplitComplex.self) else {
            return nil
        }
        let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: size, isHalfWindow: false)
        var chroma = [Double](repeating: 0, count: 12)
        var real = [Float](repeating: 0, count: size / 2)
        var imag = real
        var outReal = real
        var outImag = real
        for start in stride(from: 0, through: samples.count - size, by: size / 2) {
            try Task.checkCancellation()
            let block = samples[start..<(start + size)]
            let signal = vDSP.add(-vDSP.mean(block), block)
            guard vDSP.rootMeanSquare(signal) > 0.0001 else {
                continue
            }
            let frame = vDSP.multiply(window, signal)
            for index in real.indices {
                real[index] = frame[index * 2]
                imag[index] = frame[index * 2 + 1]
            }
            real.withUnsafeMutableBufferPointer { rp in
                imag.withUnsafeMutableBufferPointer { ip in
                    outReal.withUnsafeMutableBufferPointer { op in
                        outImag.withUnsafeMutableBufferPointer { oq in
                            guard let rp = rp.baseAddress, let ip = ip.baseAddress,
                                  let op = op.baseAddress, let oq = oq.baseAddress else {
                                return
                            }
                            let input = DSPSplitComplex(realp: rp, imagp: ip)
                            var output = DSPSplitComplex(realp: op, imagp: oq)
                            fft.forward(input: input, output: &output)
                        }
                    }
                }
            }
            let magnitude = vDSP.hypot(outReal, outImag)
            for bin in 2..<(size / 2 - 1) {
                let hz = Double(bin) * rate / Double(size)
                guard (65...1500).contains(hz), magnitude[bin] > magnitude[bin - 1], magnitude[bin] > magnitude[bin + 1] else {
                    continue
                }
                let note = Int((69 + 12 * log2(hz / 440)).rounded())
                chroma[note % 12] += Double(magnitude[bin])
            }
        }
        return keyName(chroma)
    }

    private static func keyName(_ chroma: [Double]) -> String? {
        let names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
        let major = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
        let minor = [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]
        let centered = vDSP.add(-vDSP.mean(chroma), chroma)
        var best = 0.4
        var result: String?
        for root in names.indices {
            let rotated = Array(centered[root...] + centered[..<root])
            for (suffix, profile) in [(" major", major), (" minor", minor)] {
                let weights = vDSP.add(-vDSP.mean(profile), profile)
                let scale = sqrt(vDSP.dot(weights, weights) * vDSP.dot(rotated, rotated))
                if scale > 0, vDSP.dot(weights, rotated) / scale > best {
                    best = vDSP.dot(weights, rotated) / scale
                    result = names[root] + suffix
                }
            }
        }
        return result
    }
}
