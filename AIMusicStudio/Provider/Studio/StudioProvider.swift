// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine
import Foundation

final class StudioProvider {

    // MARK: - Properties
    private let process: ProcessServiceProtocol
    let models: ModelServiceProtocol
    let player: PlayerServiceProtocol
    let library: LibraryRepositoryProtocol
    let changes = PassthroughSubject<Void, Never>()
    private let position = CurrentValueSubject<TimeInterval, Never>(.zero)
    private var handle: ProcessHandle?
    private var job: Task<Void, Never>?
    private var sample: (RenderProgress, Date)?
    var state = StudioState()
    var previewTask: Task<Void, Never>?
    let previewPlayer: PlayerServiceProtocol

    // MARK: - Init/Deinit
    init(
        process: ProcessServiceProtocol,
        models: ModelServiceProtocol,
        player: PlayerServiceProtocol,
        library: LibraryRepositoryProtocol,
        previewPlayer: PlayerServiceProtocol = PlayerService()
    ) {
        self.process = process
        self.models = models
        self.player = player
        self.library = library
        self.previewPlayer = previewPlayer
    }

    // MARK: - Internal methods
    @MainActor
    func start(_ label: String) {
        state.failure = nil
        state.busy = true
        state.status = label
        state.progress = nil
        state.remaining = nil
        sample = nil
        changes.send()
    }

    @MainActor
    func finish() {
        handle = nil
        job = nil
        state.busy = false
        state.cancelling = false
        state.transcriptionReady = models.transcriptionReady
        state.installed = Set(MusicModel.allCases.filter(models.ready))
        state.status = String.empty
        state.progress = nil
        state.remaining = nil
        changes.send()
    }

    // MARK: - Private methods
    @MainActor
    private func update(_ progress: RenderProgress) {
        if let (first, date) = sample, first.phase == progress.phase, progress.phase != .score, progress.phase != .transcribe {
            state.remaining = progress.remaining(since: first, elapsed: Date().timeIntervalSince(date))
        } else {
            sample = (progress, Date())
            state.remaining = nil
        }
        state.progress = progress
        switch progress.phase {
        case .transcribe:
            state.status = Localizations.Stage.transcribe
        case .score:
            state.status = Localizations.Stage.score
        case .compose:
            state.status = Localizations.Stage.compose
        case .render:
            state.status = Localizations.Stage.render
        case .decode:
            state.status = progress.memory == 0 ? Localizations.Stage.yueDecode : Localizations.Stage.decode
        }
        changes.send()
    }

    // MARK: - Internal methods
    @MainActor
    func publish(_ song: Song, destination: ProjectDestination = .inherit) throws {
        try library.save(song)
        try player.load(song.audio)
        state.songs.insert(song, at: 0)
        state.current = song
        state.comparison = nil
        assignPublished(song, destination: destination)
        refresh()
    }

    @MainActor
    func runEngine(_ tool: String, input: URL, output: URL, context: String) async throws -> Bool {
        guard state.cancelling == false else {
            return false
        }
        let weights = tool == "yue-synth" ? YueWeights.arguments : ["--models", StudioPaths.models.path]
        let command = Command(
            executable: Bundle.main.bundleURL.appending(path: "Contents/Helpers/\(tool)"),
            arguments: (tool == "mm-lm" ? ["--reinterpret"] : []) + weights + [
                "--request", input.path,
                "--max-seq", context,
                "--out", output.path
            ]
        )
        return await run(command)
    }

    @MainActor
    func run(_ command: Command) async -> Bool {
        let (output, child) = process.stream(command)
        handle = child
        defer {
            handle = nil
        }
        var last = String.empty
        for await event in output {
            switch event {
            case .lines(let lines):
                for line in lines {
                    if let progress = ProgressParser.parse(line) {
                        update(progress)
                    } else if line.isEmpty == false {
                        last = line
                    }
                }
            case .exit(let status):
                guard child.isCancelled == false, state.cancelling == false else {
                    return false
                }
                guard status == 0 else {
                    state.failure = Localizations.Error.engineOff(Int(status), String(last.suffix(300)))
                    return false
                }
                return true
            }
        }
        return false
    }

}

// MARK: - StudioProviderProtocol
extension StudioProvider: StudioProviderProtocol {

    var publisher: AnyPublisher<Void, Never> {
        changes.eraseToAnyPublisher()
    }

    var playbackPosition: AnyPublisher<TimeInterval, Never> {
        position.removeDuplicates().eraseToAnyPublisher()
    }

    func activate() {
        state.projectsReady = false
        state.transcriptionReady = models.transcriptionReady
        state.installed = Set(MusicModel.allCases.filter(models.ready))
        do {
            state.songs = try library.songs()
            try loadProjects()
            if let song = state.songs.first {
                try player.load(song.audio)
                state.current = song
                state.comparison = nil
            }
        } catch {
            report(error)
        }
        refresh()
    }

    func select(_ model: MusicModel) {
        guard state.busy == false else {
            return
        }
        state.model = model
        state.failure = nil
        changes.send()
    }

    func install() {
        guard state.busy == false else {
            return
        }
        start(Localizations.Stage.loading)
        job = Task { @MainActor in
            defer {
                finish()
            }
            do {
                try await models.install(state.model) { index, count in
                    await self.showDownload(index, count)
                }
            } catch where Task.isCancelled == false {
                report(error)
            } catch {
                return
            }
        }
    }

    @MainActor
    func showDownload(_ index: Int, _ count: Int) {
        state.status = Localizations.Stage.download(index, count)
        changes.send()
    }

    func generate(
        _ draft: Draft,
        copying source: Song? = nil,
        score: ScoreOptions = ScoreOptions(),
        destination: ProjectDestination = .inherit,
        reference: AudioReference? = nil
    ) {
        if let reference {
            guard draft.engine == .yue, score.preservation == .off, reference.valid,
                  reference.info.fits(draft.targetDuration), draft.mode == reference.info.mode.composition else {
                return
            }
            submit(draft, revision: nil, parent: source?.id, destination: destination, reference: reference)
            return
        }
        if score.preservation == .off {
            submit(draft, revision: nil, parent: source?.id, destination: destination)
            return
        }
        guard let source else {
            return
        }
        guard draft.engine == .yue, draft.mode == score.preservation.mode, score.valid(for: source), state.model == .yue,
              state.songs.contains(where: { $0.id == source.id }) else {
            return
        }
        var revision = Revision(source: source, kind: .cover)
        revision.cover.score = score
        submit(draft, revision: revision, destination: destination)
    }

    func revise(_ revision: Revision) {
        guard revision.valid, state.songs.contains(where: { $0.id == revision.source.id }) else {
            return
        }
        submit(revision.draft, revision: revision)
    }

    @MainActor
    private func submit(
        _ draft: Draft, revision: Revision?, parent: UUID? = nil,
        destination: ProjectDestination = .inherit, reference: AudioReference? = nil
    ) {
        guard draft.isValid, state.busy == false,
              revision?.kind == .cover || state.installed.contains(draft.engine),
              revision != nil || draft.engine == state.model else {
            return
        }
        start(Localizations.Stage.loading)
        let song = Song(
            id: UUID(),
            date: Date(),
            title: draft.displayTitle,
            draft: draft,
            sourceID: revision?.source.id ?? parent,
            operation: revision?.kind,
            reference: reference?.info
        )
        job = Task { @MainActor in
            defer {
                finish()
            }
            guard state.cancelling == false else {
                return
            }
            do {
                try await render(song, revision: revision, destination: destination, reference: reference)
            } catch where Task.isCancelled {
                return
            } catch {
                report(error)
            }
        }
    }

    func cancel() {
        guard state.busy else {
            return
        }
        state.cancelling = true
        if let handle {
            handle.cancel()
        } else {
            job?.cancel()
        }
        changes.send()
    }

    func trash(_ song: Song) {
        guard state.busy == false, let index = state.songs.firstIndex(where: { $0.id == song.id }) else {
            return
        }
        do {
            try library.trash(state.songs[index])
            state.songs.remove(at: index)
            if state.comparison?.contains(song.id) == true {
                player.endComparison()
                state.comparison = nil
            }
            if state.current?.id == song.id {
                player.unload()
                state.current = nil
            }
            state.failure = nil
            forgetProjectMember(song)
            refresh()
        } catch {
            report(error)
        }
    }

    func rename(_ song: Song, to title: String) -> Song? {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.isEmpty == false else {
            return nil
        }
        return updateSong(song) { current in
            current.rename(to: name)
        }
    }

    func favorite(_ song: Song) {
        _ = updateSong(song) { current in
            current.favorite.toggle()
        }
    }

    @MainActor
    func updateSong(_ song: Song, change: (inout Song) -> Void) -> Song? {
        guard let index = state.songs.firstIndex(where: { $0.id == song.id }) else {
            return nil
        }
        var updated = state.songs[index]
        change(&updated)
        do {
            try library.save(updated)
            state.songs[index] = updated
            if state.current?.id == song.id {
                state.current = updated
            }
            changes.send()
            return updated
        } catch {
            report(error)
            return nil
        }
    }

    func seek(_ seconds: TimeInterval) {
        player.seek(seconds)
        updatePlayback()
    }

    func updatePlayback() {
        // Keep position ticks out of the library while a native menu is tracking.
        if player.playing != state.playing || state.previewing != nil {
            refresh()
        } else {
            position.send(player.position)
        }
    }

    @MainActor
    func refresh() {
        state.previewTime = previewPlayer.position
        if previewTask == nil, previewPlayer.playing == false {
            state.previewing = nil
        }
        position.send(player.position)
        state.duration = player.duration
        state.playing = player.playing
        changes.send()
    }

    func report(_ error: Error) {
        state.failure = error.localizedDescription
        changes.send()
    }

}
