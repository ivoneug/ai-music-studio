// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine
import Foundation

final class StudioProvider {

    // MARK: - Properties
    private let process: ProcessServiceProtocol
    private let models: ModelServiceProtocol
    let player: PlayerServiceProtocol
    let library: LibraryRepositoryProtocol
    let changes = PassthroughSubject<Void, Never>()
    private var handle: ProcessHandle?
    private var installation: Task<Void, Never>?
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
        installation = nil
        state.busy = false
        state.cancelling = false
        state.installed = Set(MusicModel.allCases.filter(models.ready))
        state.status = String.empty
        state.progress = nil
        state.remaining = nil
        changes.send()
    }

    // MARK: - Private methods
    @MainActor
    private func update(_ progress: RenderProgress) {
        if let (first, date) = sample, first.phase == progress.phase, progress.phase != .score {
            state.remaining = progress.remaining(since: first, elapsed: Date().timeIntervalSince(date))
        } else {
            sample = (progress, Date())
            state.remaining = nil
        }
        state.progress = progress
        switch progress.phase {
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

    @MainActor
    private func render(_ song: Song, revision: Revision?) async throws {
        var codes: String?
        var score: String?
        if let revision, revision.kind == .remaster || song.draft.engine == .yue {
            do {
                if song.draft.engine == .yue {
                    let replay = try await library.yueReplay(for: revision.source)
                    codes = replay.semanticTokens
                    score = replay.abc
                } else {
                    codes = try await library.codes(for: revision.source)
                }
            } catch {
                state.failure = Localizations.Error.replay
                return
            }
            guard state.cancelling == false else {
                return
            }
        }
        let folder = song.audio.deletingLastPathComponent()
        let input = folder.appending(path: "request.json")
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        var saved = false
        defer {
            if saved == false {
                try? manager.removeItem(at: folder)
            }
        }
        let data = try song.draft.requestData(audioCodes: codes, operation: revision?.kind, score: score)
        try data.write(to: input, options: .atomic)
        let tool = song.draft.engine == .yue ? "yue-synth" : "mm-synth"
        guard try await runEngine(tool, input: input, output: song.audio, context: song.draft.context) else {
            return
        }
        var result = song
        if song.draft.engine == .yue {
            let replay = try await library.yueReplay(for: song)
            result.semanticFrames = replay.semanticTokens.split(separator: ",").count
            guard state.cancelling == false else {
                return
            }
            if let codes {
                let matches = revision?.kind == .extend
                    ? replay.semanticTokens.hasPrefix(codes + ",")
                    : replay.semanticTokens == codes
                guard matches, replay.abc == score else {
                    throw CocoaError(.fileReadCorruptFile)
                }
            }
        }
        try publish(result)
        saved = true
    }

    // MARK: - Internal methods
    @MainActor
    func publish(_ song: Song) throws {
        try library.save(song)
        try player.load(song.audio)
        state.songs.insert(song, at: 0)
        state.current = song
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
        let (output, child) = process.stream(command)
        handle = child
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

    func activate() {
        state.installed = Set(MusicModel.allCases.filter(models.ready))
        do {
            state.songs = try library.songs()
            if let song = state.songs.first {
                try player.load(song.audio)
                state.current = song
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
        installation = Task { @MainActor in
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
    private func showDownload(_ index: Int, _ count: Int) {
        state.status = Localizations.Stage.download(index, count)
        changes.send()
    }

    func generate(_ draft: Draft) {
        submit(draft, revision: nil)
    }

    func revise(_ revision: Revision) {
        guard revision.valid, state.songs.contains(where: { $0.id == revision.source.id }) else {
            return
        }
        submit(revision.draft, revision: revision)
    }

    @MainActor
    private func submit(_ draft: Draft, revision: Revision?) {
        guard draft.isValid, state.installed.contains(draft.engine), state.busy == false,
              revision != nil || draft.engine == state.model else {
            return
        }
        start(Localizations.Stage.loading)
        let song = Song(
            id: UUID(),
            date: Date(),
            title: draft.displayTitle,
            draft: draft,
            sourceID: revision?.source.id,
            operation: revision?.kind
        )
        Task { @MainActor in
            defer {
                finish()
            }
            guard state.cancelling == false else {
                return
            }
            do {
                try await render(song, revision: revision)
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
        installation?.cancel()
        handle?.cancel()
        changes.send()
    }

    func trash(_ song: Song) {
        guard state.busy == false, let index = state.songs.firstIndex(where: { $0.id == song.id }) else {
            return
        }
        do {
            try library.trash(state.songs[index])
            state.songs.remove(at: index)
            if state.current?.id == song.id {
                player.unload()
                state.current = nil
            }
            state.failure = nil
            refresh()
        } catch {
            report(error)
        }
    }

    func favorite(_ song: Song) {
        guard let index = state.songs.firstIndex(where: { $0.id == song.id }) else {
            return
        }
        var updated = state.songs[index]
        updated.favorite.toggle()
        do {
            try library.save(updated)
            state.songs[index] = updated
            if state.current?.id == song.id {
                state.current = updated
            }
            changes.send()
        } catch {
            report(error)
        }
    }

    func play(_ song: Song) {
        do {
            if state.current?.id != song.id {
                try player.load(song.audio)
                state.current = song
            }
            player.toggle()
            refresh()
        } catch {
            report(error)
        }
    }

    func seek(_ seconds: TimeInterval) {
        player.seek(seconds)
        refresh()
    }

    func refresh() {
        state.previewTime = previewPlayer.position
        if previewTask == nil, previewPlayer.playing == false {
            state.previewing = nil
        }
        state.position = player.position
        state.duration = player.duration
        state.playing = player.playing
        changes.send()
    }

    func report(_ error: Error) {
        state.failure = error.localizedDescription
        changes.send()
    }

}
