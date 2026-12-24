// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct Command {
    let executable: URL
    let arguments: [String]
}

enum ProcessOutput {
    case lines([String])
    case exit(status: Int32)
}
