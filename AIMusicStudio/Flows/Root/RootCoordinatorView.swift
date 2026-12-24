// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct RootCoordinatorView: View {

    // MARK: - Properties
    @StateObject private var coordinator = RootCoordinator()

    // MARK: - Layout
    var body: some View {
        StudioView(model: coordinator.studio, section: coordinator.section)
    }

}
