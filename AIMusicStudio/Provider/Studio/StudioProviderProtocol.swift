// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine
import Foundation

enum StudioPreview: Equatable {
    case full(URL)
    case selection(URL, Range<Int>)
}

struct StudioState {
    var catalog = ProjectCatalog()
    var projectsReady = true
    var songs: [Song] = []
    var current: Song?
    var comparison: TrackComparison?
    var model = MusicModel.defaultModel
    var transcriptionReady = false
    var installed = Set<MusicModel>()
    var ready: Bool {
        installed.contains(model)
    }
    var busy = false
    var cancelling = false
    var status = String.empty
    var progress: RenderProgress?
    var remaining: Int?
    var failure: String?
    var duration: TimeInterval = .zero
    var playing = false
    var takes: [SectionTake] = []
    var previewing: StudioPreview?
    var previewTime: TimeInterval = 0
    var history: [SectionEdit] = []
}

@MainActor
protocol StudioProviderProtocol: AnyObject {
    var publisher: AnyPublisher<Void, Never> { get }
    var playbackPosition: AnyPublisher<TimeInterval, Never> { get }
    var state: StudioState { get }
    func activate()
    func select(_ model: MusicModel)
    func exportAlbum(_ id: UUID, to folder: URL) async throws -> URL
    func changeProject(_ change: ProjectChange) -> Bool
    func readReference(_ url: URL) async throws -> ReferenceSource
    func generate(_ draft: Draft, copying source: Song?, score: ScoreOptions, destination: ProjectDestination, reference: AudioReference?)
    func revise(_ revision: Revision)
    func loadHistory(_ source: Song)
    func reinterpret(_ source: Song, edit: SectionEdit)
    func audition(_ preview: StudioPreview?)
    func apply(_ take: SectionTake, fade: Double, save: Bool) async -> Bool
    func closeEditor()
    func install()
    func cancel()
    func trash(_ song: Song)
    func rename(_ song: Song, to title: String) -> Song?
    func favorite(_ song: Song)
    func saveNote(_ text: String, for song: Song) -> Bool
    func compare(_ first: UUID, _ second: UUID) -> Bool
    func listen(_ id: UUID)
    func endComparison()
    func play(_ song: Song)
    func seek(_ seconds: TimeInterval)
    func updatePlayback()
    func report(_ error: Error)
}
