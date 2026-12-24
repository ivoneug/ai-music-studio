// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine
import Foundation

struct StudioState {
    var songs: [Song] = []
    var current: Song?
    var ready = false
    var busy = false
    var cancelling = false
    var status = String.empty
    var progress: RenderProgress?
    var remaining: Int?
    var failure: String?
    var position: TimeInterval = .zero
    var duration: TimeInterval = .zero
    var playing = false
}

@MainActor
protocol StudioProviderProtocol: AnyObject {
    var publisher: AnyPublisher<Void, Never> { get }
    var state: StudioState { get }
    func activate()
    func generate(_ draft: Draft)
    func revise(_ revision: Revision)
    func install()
    func cancel()
    func trash(_ song: Song)
    func favorite(_ song: Song)
    func play(_ song: Song)
    func seek(_ seconds: TimeInterval)
    func refresh()
    func report(_ error: Error)
}
