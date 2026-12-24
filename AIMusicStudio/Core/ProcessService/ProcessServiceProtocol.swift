// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

protocol ProcessServiceProtocol: AnyObject {
    func stream(_ command: Command) -> (AsyncStream<ProcessOutput>, ProcessHandle)
}
