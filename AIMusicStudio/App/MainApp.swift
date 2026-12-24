// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

@main
struct MainApp: App {

    // MARK: - Layout
    var body: some Scene {
        Window("AI Music Studio", id: "studio") {
            if AppInfo.isRunningTests == false {
                RootCoordinatorView()
                    .frame(minWidth: 800, minHeight: 610)
            }
        }
        .defaultSize(width: 1000, height: 740)
        .commands {
            TextEditingCommands()
        }
    }

}
