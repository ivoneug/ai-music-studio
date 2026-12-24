// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

public enum ServiceLocator: ServiceLocatorProtocol {

    // MARK: - Properties
    private static let locator: Resolver = makeLocator()

    // MARK: - Public methods
    public static func resolve<Service>(_ type: Service.Type) -> Service {
        locator.resolve(type)
    }

}

private extension ServiceLocator {

    static func makeLocator() -> Resolver {
        ServiceResolver()
            .register(ProcessServiceProtocol.self) { _ in
                ProcessService()
            }
            .register(ModelServiceProtocol.self) { _ in
                ModelService()
            }
            .register(PlayerServiceProtocol.self) { _ in
                PlayerService()
            }
    }

}
