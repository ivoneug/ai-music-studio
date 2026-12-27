// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AVFoundation
import Foundation

protocol PlayerServiceProtocol {
    var position: TimeInterval { get }
    var duration: TimeInterval { get }
    var playing: Bool { get }
    func load(_ url: URL) throws
    func load(_ data: Data) throws
    func compare(_ first: URL, _ second: URL, from offset: TimeInterval) throws
    func swapTracks()
    func endComparison()
    func unload()
    func toggle()
    func seek(_ position: TimeInterval)
}

final class PlayerService: NSObject {
    private var player: AVAudioPlayer?
    private var alternate: AVAudioPlayer?
    private var synchronizedPlayback = false

    private func startPair(_ left: AVAudioPlayer, _ right: AVAudioPlayer, from offset: TimeInterval) -> Bool {
        let start = offset >= min(left.duration, right.duration) ? 0 : max(0, offset)
        left.currentTime = start
        right.currentTime = start
        guard left.prepareToPlay(), right.prepareToPlay() else {
            return false
        }
        let clock = left.deviceCurrentTime + 0.06
        guard left.play(atTime: clock), right.play(atTime: clock) else {
            left.pause()
            right.pause()
            return false
        }
        return true
    }
}

// MARK: - PlayerServiceProtocol
extension PlayerService: PlayerServiceProtocol {

    var position: TimeInterval {
        player?.currentTime ?? .zero
    }

    var duration: TimeInterval {
        min(player?.duration ?? .zero, alternate?.duration ?? .infinity)
    }

    var playing: Bool {
        synchronizedPlayback || player?.isPlaying == true
    }

    func load(_ url: URL) throws {
        let next = try AVAudioPlayer(contentsOf: url)
        unload()
        player = next
    }

    func load(_ data: Data) throws {
        let next = try AVAudioPlayer(data: data)
        unload()
        player = next
    }

    func compare(_ first: URL, _ second: URL, from offset: TimeInterval) throws {
        let left = try AVAudioPlayer(contentsOf: first)
        let right = try AVAudioPlayer(contentsOf: second)
        right.volume = 0
        left.delegate = self
        right.delegate = self
        guard startPair(left, right, from: offset) else {
            throw CocoaError(.fileReadUnknown)
        }
        unload()
        player = left
        alternate = right
        synchronizedPlayback = true
    }

    func swapTracks() {
        guard let current = player, let next = alternate else {
            return
        }
        current.volume = 0
        next.volume = 1
        player = next
        alternate = current
    }

    func endComparison() {
        alternate?.stop()
        alternate = nil
        player?.delegate = nil
        synchronizedPlayback = false
    }

    func unload() {
        endComparison()
        player?.stop()
        player = nil
    }

    func toggle() {
        if playing {
            player?.pause()
            alternate?.pause()
            synchronizedPlayback = false
        } else if let player, let alternate {
            synchronizedPlayback = startPair(player, alternate, from: position)
        } else {
            player?.play()
        }
    }

    func seek(_ position: TimeInterval) {
        let resume = synchronizedPlayback
        if resume {
            toggle()
        }
        let target = min(duration, max(0, position))
        player?.currentTime = target
        alternate?.currentTime = target
        if resume && target < duration {
            toggle()
        }
    }

}

extension PlayerService: AVAudioPlayerDelegate {

    func audioPlayerDidFinishPlaying(_ sender: AVAudioPlayer, successfully flag: Bool) {
        guard synchronizedPlayback, sender === player || sender === alternate else {
            return
        }
        toggle()
        seek(0)
    }

}
