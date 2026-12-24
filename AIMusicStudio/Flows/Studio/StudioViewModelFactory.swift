// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Combine

@MainActor
enum StudioViewModelFactory {

    static func build(with navigation: CurrentValueSubject<RootCoordinator.NavigationEvent?, Never>) -> StudioViewModel {
        @Dependency var provider: StudioProviderProtocol
        return StudioViewModel(provider: provider, navigation: navigation)
    }

}
