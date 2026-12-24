// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

public enum ProviderLocator: ServiceLocatorProtocol {

    // MARK: - Properties
    private static let locator: Resolver = makeLocator()

    // MARK: - Public methods
    public static func resolve<Service>(_ type: Service.Type) -> Service {
        locator.resolve(type)
    }

}

private extension ProviderLocator {

    static func makeLocator() -> Resolver {
        ServiceResolver()
            .register(StudioProviderProtocol.self) { _ in
                StudioProvider(
                    process: ServiceLocator.resolve(ProcessServiceProtocol.self),
                    models: ServiceLocator.resolve(ModelServiceProtocol.self),
                    player: ServiceLocator.resolve(PlayerServiceProtocol.self),
                    library: RepositoryLocator.resolve(LibraryRepositoryProtocol.self)
                )
            }
    }

}
