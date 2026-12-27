// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine
import Foundation

@MainActor
final class RootCoordinator: ObservableObject {

    // MARK: - Nested types
    enum NavigationEvent: Hashable {
        case project(UUID)
        case album(UUID)
        case home
        case library
        case favorites
        case settings
    }

    // MARK: - Properties
    @Published private(set) var section = NavigationEvent.home
    let studio: StudioViewModel
    private let navigation = CurrentValueSubject<NavigationEvent?, Never>(nil)
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init/Deinit
    init() {
        studio = StudioViewModelFactory.build(with: navigation)
        bindPublishers()
    }

    // MARK: - Private methods
    private func bindPublishers() {
        navigation
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in
                self?.section = $0
            }
            .store(in: &cancellables)
    }

}
