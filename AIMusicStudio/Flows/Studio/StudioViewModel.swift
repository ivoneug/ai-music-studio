// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AppKit
import Combine
import UniformTypeIdentifiers

@MainActor
final class StudioViewModel: ObservableObject {

    // MARK: - Properties
    @Published private(set) var state = StudioState()
    @Published private(set) var peaks: [CGFloat] = []
    @Published var draft = Draft()
    private var analysis: Task<[CGFloat], Error>?
    private let provider: StudioProviderProtocol
    private let navigation: CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>
    private var cancellables = Set<AnyCancellable>()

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

    func reuse(_ song: Song) {
        draft = song.draft
        open(.create)
    }

    func generate() {
        provider.generate(draft)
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
    private func analyze(_ url: URL?) {
        analysis?.cancel()
        peaks = []
        guard let url else {
            return
        }
        let task = Task.detached(priority: .utility) {
            try WaveformParser.peaks(url: url)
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
            .map { $0.current?.audio }
            .removeDuplicates()
            .sink { [weak self] url in
                self?.analyze(url)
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
                if self?.state.playing == true {
                    self?.provider.refresh()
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
