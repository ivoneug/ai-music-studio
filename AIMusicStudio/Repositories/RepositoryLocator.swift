// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

public enum RepositoryLocator: ServiceLocatorProtocol {

    // MARK: - Properties
    private static let locator: Resolver = makeLocator()

    // MARK: - Public methods
    public static func resolve<Service>(_ type: Service.Type) -> Service {
        locator.resolve(type)
    }

}

private extension RepositoryLocator {

    static func makeLocator() -> Resolver {
        ServiceResolver()
            .register(LibraryRepositoryProtocol.self) { _ in
                LibraryRepository()
            }
    }

}
