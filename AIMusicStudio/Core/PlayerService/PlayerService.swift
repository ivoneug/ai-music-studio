// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AVFoundation
import Foundation

protocol PlayerServiceProtocol {
    var position: TimeInterval { get }
    var duration: TimeInterval { get }
    var playing: Bool { get }
    func load(_ url: URL) throws
    func load(_ data: Data) throws
    func unload()
    func toggle()
    func seek(_ position: TimeInterval)
}

final class PlayerService {
    private var player: AVAudioPlayer?
}

// MARK: - PlayerServiceProtocol
extension PlayerService: PlayerServiceProtocol {

    var position: TimeInterval {
        player?.currentTime ?? .zero
    }

    var duration: TimeInterval {
        player?.duration ?? .zero
    }

    var playing: Bool {
        player?.isPlaying == true
    }

    func load(_ url: URL) throws {
        player = try AVAudioPlayer(contentsOf: url)
    }

    func load(_ data: Data) throws {
        player = try AVAudioPlayer(data: data)
    }

    func unload() {
        player?.stop()
        player = nil
    }

    func toggle() {
        if playing {
            player?.pause()
        } else {
            player?.play()
        }
    }

    func seek(_ position: TimeInterval) {
        player?.currentTime = position
    }

}
