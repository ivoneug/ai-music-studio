// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class StudioViewModel: ObservableObject {

    // MARK: - Properties
    @Published private(set) var state = StudioState()
    @Published private(set) var peaks: [CGFloat] = []
    @Published private var storedDraft = Draft()
    @Published private(set) var seed = SeedSelection()
    @Published var albumExport: Task<Void, Never>?
    @Published var pendingAlbumDeletion: MusicAlbum?
    @Published var projectSheet: ProjectSheet?
    @Published var pendingProjectDeletion: MusicProject?
    @Published private(set) var destination = ProjectDestination.unassigned
    @Published var copyOptions: CopyOptions?
    @Published private(set) var draftID = UUID()
    @Published var pendingDeletion: Song?
    @Published var editSource: Song?
    @Published private(set) var music: MusicAnalysis?
    @Published private(set) var copiedSong: Song?
    @Published private(set) var score = ScoreOptions()
    @Published var revision: Revision?
    private var analysis: Task<[CGFloat], Error>?
    let provider: StudioProviderProtocol
    let navigation: CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Computed properties
    var playbackPosition: AnyPublisher<TimeInterval, Never> {
        provider.playbackPosition
    }

    var preservation: Preservation { score.preservation }
    var shift: Transposition { score.shift }

    var draft: Draft {
        get {
            storedDraft
        }
        set {
            guard provider.state.busy == false else {
                return
            }
            if provider.state.model != newValue.engine {
                provider.select(newValue.engine)
                state = provider.state
            }
            if newValue.instrumental && shift.target == .vocal {
                score.shift = Transposition()
            }
            storedDraft = newValue
        }
    }

    // MARK: - Init/Deinit
    init(provider: StudioProviderProtocol, navigation: CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>) {
        self.provider = provider
        self.navigation = navigation
        bindPublishers()
        provider.activate()
        state = provider.state
    }

    // MARK: - Internal methods
    func open(_ section: RootCoordinator.NavigationEvent) {
        navigation.send(section)
    }

    func syncProjects() {
        state = provider.state
    }

    func chooseDestination(_ value: ProjectDestination) {
        guard canOrganize else {
            return
        }
        destination = value
    }

    func newSong() {
        guard provider.state.busy == false else {
            return
        }
        copyOptions = nil
        copiedSong = nil
        destination = .unassigned
        score = ScoreOptions()
        seed = SeedSelection()
        draft = Draft()
        draftID = UUID()
        open(.home)
    }

    func applyCopy(_ options: CopyOptions) {
        guard provider.state.busy == false, copyOptions?.id == options.id, options.score.valid(for: options.source) else {
            return
        }
        var target = options.destination
        if options.creatingProject {
            let project = MusicProject(name: options.projectName)
            guard changeProject(.create(project)) else {
                return
            }
            target = .project(project.id)
        }
        copyOptions = nil
        if options.editing == false {
            reuse(options.source)
        }
        if options.score.preservation != .off {
            select(.yue)
        }
        chooseDestination(target)
        score = options.score.preservation == .off ? ScoreOptions() : options.score
    }

    func reuse(_ song: Song) {
        guard provider.state.busy == false else {
            return
        }
        score = ScoreOptions()
        copiedSong = song
        destination = .inherit
        draft = song.draft
        draft.acousticSeed = nil
        var restored = SeedSelection()
        restored.enter(String(song.draft.resolvedSeed))
        restored.toggle()
        seed = restored
        draftID = UUID()
        open(.home)
    }

    func preserve(_ option: Preservation) {
        guard copiedSong != nil, draft.engine == .yue, provider.state.busy == false else {
            return
        }
        score.preservation = option
        if option == .off {
            score.shift = Transposition()
        }
    }

    func transpose(_ value: Transposition) {
        guard provider.state.busy == false, preservation != .off, draft.engine == .yue,
              value.target == .all || draft.instrumental == false else {
            return
        }
        score.shift = value
    }

    func select(_ model: MusicModel) {
        guard provider.state.busy == false else {
            return
        }
        if model != .yue {
            preserve(.off)
        }
        draft.model = model
    }

    func generate() {
        guard draft.isValid, provider.state.ready, provider.state.busy == false, let value = seed.next() else {
            return
        }
        draft.seed = value
        var request = draft
        if let mode = preservation.mode, request.engine == .yue, copiedSong != nil {
            request.mode = mode
        }
        provider.generate(request, copying: copiedSong, score: score, destination: destination)
    }

    func enterSeed(_ value: String) {
        guard provider.state.busy == false else {
            return
        }
        seed.enter(value)
    }

    func rollSeed() {
        guard provider.state.busy == false else {
            return
        }
        seed.roll()
    }

    func toggleSeed() {
        guard provider.state.busy == false else {
            return
        }
        seed.toggle()
    }

    func coverDuration(_ song: Song) async -> Int {
        let seconds = (try? await WaveformParser.duration(song.audio)) ?? song.length
        return min(max(seconds, Draft.durations.lowerBound), Draft.durations.upperBound)
    }

    func importScore() async throws -> (String, String)? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [UTType(filenameExtension: "abc") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        let notation = try await ScoreParser.read(url, mode: nil)
        return (url.lastPathComponent, notation)
    }

    func revise(_ selection: Revision) {
        guard selection.valid, provider.state.busy == false,
              selection.kind == .cover || provider.state.installed.contains(selection.draft.engine) else {
            return
        }
        provider.revise(selection)
        revision = nil
    }

    func prepareEditor(_ song: Song) async {
        music = nil
        provider.loadHistory(song)
        if provider.state.playing, let current = provider.state.current {
            provider.play(current)
        }
        do {
            let result = try await MusicAnalysis.analyze(song.audio)
            if Task.isCancelled == false {
                music = result
            }
        } catch where Task.isCancelled == false {
            provider.report(error)
        } catch {
            return
        }
    }

    func reinterpret(_ edit: SectionEdit) {
        guard let editSource, let music, edit.valid, edit.range.upperBound <= music.lastFrame else {
            return
        }
        provider.reinterpret(editSource, edit: edit)
    }

    func audition(_ url: URL) {
        provider.audition(.full(url))
    }

    func playSelection(_ range: Range<Int>) {
        guard let editSource, let music, range.lowerBound >= 0, range.count >= SectionEdit.rate, range.upperBound <= music.lastFrame else {
            return
        }
        provider.audition(.selection(editSource.audio, range))
    }

    func stopSelection() {
        if case .selection = provider.state.previewing {
            provider.audition(nil)
        }
    }

    func apply(_ take: SectionTake, fade: Double, save: Bool) {
        if save == false, provider.state.previewing == .full(take.preview) {
            provider.audition(nil)
            return
        }
        Task { @MainActor in
            if await provider.apply(take, fade: fade, save: save), save {
                closeEditor()
            }
        }
    }

    func closeEditor() {
        guard provider.state.busy == false else {
            return
        }
        provider.closeEditor()
        editSource = nil
        music = nil
    }

    func install() {
        provider.install()
    }

    func cancel() {
        provider.cancel()
    }

    func play(_ song: Song) {
        provider.play(song)
    }

    func seek(_ seconds: TimeInterval) {
        provider.seek(seconds)
    }

    func trash(_ song: Song) {
        provider.trash(song)
        if copiedSong?.id == song.id, provider.state.songs.contains(where: { $0.id == song.id }) == false {
            copiedSong = nil
            if destination == .inherit {
                destination = .unassigned
            }
            score = ScoreOptions()
        }
    }

    func rename(_ song: Song, to title: String) -> Bool {
        guard let updated = provider.rename(song, to: title) else {
            return false
        }
        if copiedSong?.id == updated.id {
            copiedSong = updated
        }
        state = provider.state
        return true
    }

    func favorite(_ song: Song) {
        provider.favorite(song)
    }

    func export(_ song: Song) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.wav]
        panel.nameFieldStringValue = song.title.replacingOccurrences(of: "/", with: "-") + ".wav"
        guard panel.runModal() == .OK, let url = panel.url, url.standardizedFileURL != song.audio.standardizedFileURL else {
            return
        }
        do {
            try Data(contentsOf: song.audio, options: .mappedIfSafe).write(to: url, options: .atomic)
        } catch {
            provider.report(error)
        }
    }

    // MARK: - Private methods
    private func analyze(_ url: URL?, duration: TimeInterval?) {
        analysis?.cancel()
        peaks = []
        guard let url else {
            return
        }
        let task = Task.detached(priority: .utility) {
            try WaveformParser.peaks(url: url, duration: duration)
        }
        analysis = task
        Task { [weak self] in
            if let values = try? await task.value, task.isCancelled == false {
                self?.peaks = values
            }
        }
    }

    private func bindPublishers() {
        $state
            .map { state -> (URL?, TimeInterval?) in
                (state.current?.audio, state.comparison == nil ? nil : state.duration)
            }
            .removeDuplicates(by: ==)
            .sink { [weak self] value in
                self?.analyze(value.0, duration: value.1)
            }
            .store(in: &cancellables)
        provider.publisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                guard let self else {
                    return
                }
                state = provider.state
            }
            .store(in: &cancellables)
        Timer.publish(every: 0.25, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                if self?.state.playing == true || self?.state.previewing != nil {
                    self?.provider.updatePlayback()
                }
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
            .sink { [weak self] _ in
                self?.cancel()
            }
            .store(in: &cancellables)
    }

}
